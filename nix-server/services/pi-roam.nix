{
  config,
  pkgs,
  user,
  ...
}:

let
  serviceName = "pi-roam";
  serviceDomain = "${serviceName}.${config.homelab.domain}";

  # Pi Roam keeps its data outside the agent's workspace and enforces private
  # permissions itself. Keep it on the host, mounted into the container.
  hostDataDir = "/home/${user.name}/services/${serviceName}";
  containerDataDir = "/var/lib/pi-roam";
  hostPluginDir = "${containerDataDir}/.config/pi/plugins/homelab-public-host";

  userGroup = config.users.users.${user.name}.group;
  userGid = config.users.groups.${userGroup}.gid;

  piRoam = pkgs.callPackage ./pi-roam-package.nix { };

  # Pi Roam's public-address plugin stores allowed Host headers in its mutable
  # data store, not in pi.json. This tiny local plugin contributes the homelab
  # hostname to the HTTP admission and public-address registries declaratively,
  # and adds GET /_pi-roam/sign-in/local/ for linkless non-owner sign-in.
  piRoamHostPlugin = pkgs.runCommand "pi-roam-homelab-host-plugin" { } ''
    mkdir -p $out
    cat > $out/plugin.json <<'EOF'
{
  "name": "homelab.public-host",
  "version": "0.1.0",
  "title": "Homelab public host",
  "description": "Allows the homelab reverse proxy host name, advertises it as this Pi's public address, and adds linkless local sign-in."
}
EOF
    cat > $out/plugin.ts <<'EOF'
import { plugin } from "@earendil-works/pi-roam/v1";

export const publicHostPlugin = plugin("homelab.public-host");

export const messages = publicHostPlugin.messages({
  en: {
    localSignIn: "Local sign-in",
  },
});
EOF
    cat > $out/server.ts <<'EOF'
import { arr, contribute, defineFacet, method, obj, PersonId, PI_WORKSPACE, SIGN_IN_STORAGE, str, Workspace } from "@earendil-works/pi-roam/v1";
import { Http, PageHeadScripts, People, PublicAddresses } from "@earendil-works/pi-roam/v1/server";
import { SignInFlow, SignInProviders } from "@earendil-works/pi-roam/v1/server/sign-in";
import { messages, publicHostPlugin } from "./plugin.ts";

const host = "${serviceDomain}";
const localProvider = "local";
const pluginSource = { kind: "plugin", plugin: publicHostPlugin.name, name: "local-sign-in" };

const CRYPTO_RANDOM_UUID_POLYFILL = [
  "(() => {",
  "  const c = globalThis.crypto;",
  '  if (!c || typeof c.randomUUID === "function" || typeof c.getRandomValues !== "function") return;',
  "  const bytes = new Uint8Array(16);",
  "  const hex = (b) => b.toString(16).padStart(2, '0');",
  "  const uuid = () => {",
  "    c.getRandomValues(bytes);",
  "    bytes[6] = (bytes[6] & 0x0f) | 0x40;",
  "    bytes[8] = (bytes[8] & 0x3f) | 0x80;",
  "    const s = Array.from(bytes, hex);",
  "    return s.slice(0, 4).join(\"\") + '-' + s.slice(4, 6).join(\"\") + '-' + s.slice(6, 8).join(\"\") + '-' + s.slice(8, 10).join(\"\") + '-' + s.slice(10, 16).join(\"\");",
  "  };",
  '  Object.defineProperty(c, "randomUUID", { value: uuid, configurable: true, writable: true });',
  "})();",
].join("\n");

const LocalUser = obj({ person: PersonId, name: str({ min: 1, max: 200 }) });

const LocalUsersDoc = publicHostPlugin.document("local-users", {
  schema: obj({ users: arr(LocalUser) }),
  version: 1,
  persist: true,
  checkpointWhen: () => true,
  initial: () => ({ users: [] }),
});

const LocalUsersStore = publicHostPlugin.local("local-users-store", {
  version: 1,
  params: {},
  members: {
    list: method(obj({}), arr(LocalUser)),
    add: method(obj({ person: PersonId, name: str({ min: 1, max: 200 }) }), arr(LocalUser)),
  },
});

const LocalRoleAdmin = publicHostPlugin.local("local-role-admin", {
  version: 1,
  params: {},
  members: {
    grantEditor: method(obj({ person: PersonId }), obj({})),
  },
});

function escapeHtml(text: string): string {
  return text
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function signInPage(nonce: string, users: readonly { person: string; name: string }[]): string {
  const rows =
    users.length === 0
      ? "<p>No users yet. Create one below.</p>"
      : "<ul>" +
        users
          .map(
            (user) =>
              '<li><button type="button" data-person="' +
              escapeHtml(user.person) +
              '">' +
              escapeHtml(user.name) +
              "</button></li>",
          )
          .join("") +
        "</ul>";
  const script = [
    "const STORAGE = " + JSON.stringify(SIGN_IN_STORAGE) + ";",
    "if (localStorage.getItem(STORAGE)) {",
    '  location.replace("/");',
    "} else {",
    '  const app = document.getElementById("app");',
    "  app.hidden = false;",
    '  const status = document.getElementById("status");',
    "  const signIn = async (body) => {",
    '    const res = await fetch(location.pathname, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });',
    "    if (!res.ok) { status.textContent = 'Could not sign in.'; return; }",
    "    const answer = await res.json();",
    "    localStorage.setItem(STORAGE, answer.token);",
    '    location.replace(answer.open || "/");',
    "  };",
    '  for (const button of document.querySelectorAll("button[data-person]")) {',
    '    button.addEventListener("click", () => signIn({ person: button.dataset.person }));',
    "  }",
    '  document.getElementById("create").addEventListener("submit", (event) => {',
    "    event.preventDefault();",
    '    const name = document.getElementById("name").value.trim();',
    "    if (name) signIn({ name });",
    "  });",
    "}",
  ].join("\n");
  return [
    '<!doctype html><html lang="en"><head><meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    "<title>Pi Roam</title></head><body>",
    '<div id="app" hidden>',
    "<h1>Sign in</h1>",
    rows,
    '<form id="create">',
    '<label for="name">Create a new user</label> ',
    '<input id="name" name="name" maxlength="200" autocomplete="name" required> ',
    '<button type="submit">Create</button>',
    "</form>",
    '<p id="status"></p>',
    "</div>",
    '<script nonce="' + nonce + '">',
    script,
    "</script></body></html>",
  ].join("");
}

export default defineFacet((host_) => {
  contribute(host_, publicHostPlugin.id("crypto-polyfill"), (self) => {
    self.contribute(PageHeadScripts, { source: CRYPTO_RANDOM_UUID_POLYFILL, when: "always" });
  });

  contribute(host_, publicHostPlugin.id("admission"), (self) => {
    self.contribute(Http, {
      relays: [
        {
          name: "homelab-http",
          verify: (request) => {
            if (request.headers.get("x-pi-roam-relay") !== "homelab-pi-roam") return undefined;
            const proto = request.headers.get("x-forwarded-proto");
            const forwardedHost = request.headers.get("x-forwarded-host");
            if ((proto !== "http" && proto !== "https") || forwardedHost !== host) return undefined;
            return { origin: proto + "://" + host };
          },
        },
      ],
    });
    self.contribute(PublicAddresses, { kind: "host", origin: "http://" + host });
  });

  host_.serve(LocalUsersStore, (_params, self) => {
    const stored = self.document(LocalUsersDoc);
    return {
      list: () => [...stored.value.users],
      add: async ({ person, name }, ctx) => {
        let users = [];
        await stored.change((draft) => {
          const rest = draft.users.filter((user) => user.person !== person);
          users = [...rest, { person, name }];
          draft.users = users;
        }, ctx);
        return users;
      },
    };
  });

  host_.serve(LocalRoleAdmin, (_params, self) => {
    const workspace = self.get(Workspace, { workspace: PI_WORKSPACE });
    return {
      grantEditor: async ({ person }, ctx) => {
        await workspace.setRole({ party: { kind: "person", person }, role: "editor" }, ctx);
        return {};
      },
    };
  });

  contribute(host_, publicHostPlugin.id("local-sign-in"), (self) => {
    self.contribute(SignInProviders, {
      name: localProvider,
      title: messages.message("localSignIn"),
      routes: {
        "GET /": async (request, ctx) => {
          const people = await ctx.get(People, {});
          const owner = await people.owner({}, ctx);
          const store = await ctx.get(LocalUsersStore, {});
          const stored = await store.list({}, ctx);
          const users = [];
          for (const user of stored) {
            if (user.person === owner.person) continue;
            const named = await people.named({ person: user.person }, ctx);
            if (named !== null) users.push({ person: named.person, name: named.name });
          }
          return { kind: "html", body: signInPage(request.nonce, users) };
        },
        "POST /": async (request, ctx) => {
          const body = await request.json();
          const people = await ctx.get(People, {});
          let personId;
          let name;
          if (body !== null && typeof body === "object" && typeof body.person === "string") {
            const store = await ctx.get(LocalUsersStore, {});
            const stored = await store.list({}, ctx);
            const found = stored.find((user) => user.person === body.person);
            if (found === undefined) return { kind: "json", status: 403, value: { error: "unknown-user" } };
            const named = await people.named({ person: found.person }, ctx);
            if (named === null) return { kind: "json", status: 403, value: { error: "unknown-user" } };
            personId = named.person;
            name = named.name;
          } else if (
            body !== null &&
            typeof body === "object" &&
            typeof body.name === "string" &&
            body.name.trim() !== "" &&
            body.name.trim().length <= 200
          ) {
            name = body.name.trim();
            personId = await people.createPerson({ name, madeBy: pluginSource }, ctx);
            const admin = await ctx.get(LocalRoleAdmin, {});
            await admin.grantEditor({ person: personId }, ctx);
            const store = await ctx.get(LocalUsersStore, {});
            await store.add({ person: personId, name }, ctx);
          } else {
            return { kind: "json", status: 400, value: { error: "name-required" } };
          }
          const flow = await ctx.get(SignInFlow, {});
          await flow.identify({ provider: localProvider, subject: personId, person: personId }, ctx);
          const done = await flow.complete(
            {
              provider: localProvider,
              subject: personId,
              name,
              makes: "none",
              label: "Local sign-in",
              kind: "browser",
            },
            ctx,
          );
          if (done.kind !== "signed-in") return { kind: "json", status: 403, value: { error: "sign-in-failed" } };
          return { kind: "json", value: { token: done.issued.token, open: "/" } };
        },
      },
    });
  });
});
EOF
  '';

  imageTools = pkgs.buildEnv {
    name = "pi-roam-image-tools";
    paths = [
      pkgs.bashInteractive
      pkgs.coreutils
      pkgs.curl
      pkgs.diffutils
      pkgs.fd
      pkgs.findutils
      pkgs.gawk
      pkgs.git
      pkgs.gnugrep
      pkgs.gnused
      pkgs.gnutar
      pkgs.gzip
      pkgs.jq
      pkgs.nodejs_26 # provides npm for plugin installs
      pkgs.openssh
      pkgs.patch
      pkgs.procps
      pkgs.ripgrep
      pkgs.which
    ];
    pathsToLink = [ "/bin" ];
  };

  piRoamImage = pkgs.dockerTools.buildLayeredImage {
    name = serviceName;
    tag = "latest";
    contents = [
      piRoam
      imageTools
      pkgs.dockerTools.usrBinEnv
      pkgs.dockerTools.caCertificates
      (pkgs.writeTextDir "etc/passwd" ''
        root:x:0:0::/root:/bin/bash
        ${user.name}:x:${toString user.uid}:${toString userGid}::${containerDataDir}:/bin/bash
      '')
      (pkgs.writeTextDir "etc/group" ''
        root:x:0:
        ${userGroup}:x:${toString userGid}:
      '')
    ];
    extraCommands = ''
      mkdir -p tmp
      chmod 1777 tmp
    '';
    fakeRootCommands = ''
      mkdir -p var/lib/pi-roam run/pi-roam
      chown ${toString user.uid}:${toString userGid} var/lib/pi-roam run/pi-roam
      chmod 0700 var/lib/pi-roam run/pi-roam
    '';
    config = {
      User = "${toString user.uid}:${toString userGid}";
      WorkingDir = containerDataDir;
      Cmd = [ "${piRoam}/bin/pi-roam" "server" "--port" "8799" ];
      Env = [
        "HOME=${containerDataDir}"
        "XDG_CONFIG_HOME=${containerDataDir}/.config"
        "XDG_DATA_HOME=${containerDataDir}/.local/share"
        "XDG_STATE_HOME=${containerDataDir}/.local/state"
        "XDG_CACHE_HOME=${containerDataDir}/.cache"
        "XDG_RUNTIME_DIR=/run/pi-roam"
        "PATH=/bin:/usr/bin"
        "SHELL=/bin/bash"
        "SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
        "LANG=C.UTF-8"
      ];
    };
  };
in
{
  systemd.tmpfiles.rules = [
    "d ${hostDataDir} 0700 ${user.name} users -"
    "d ${hostDataDir}/.config 0700 ${user.name} users -"
    "d ${hostDataDir}/.config/pi 0700 ${user.name} users -"
    "d ${hostDataDir}/.config/pi/server 0700 ${user.name} users -"
    "d ${hostDataDir}/.config/pi/server/default 0700 ${user.name} users -"
    "d ${hostDataDir}/.config/pi/plugins 0700 ${user.name} users -"
    "d ${hostDataDir}/.config/pi/plugins/homelab-public-host 0700 ${user.name} users -"
  ];

  # Use the same Podman/OCI-container mechanism as the other nix-server
  # services. The image is built by Nix and loaded by Podman before start.
  virtualisation.oci-containers.containers.${serviceName} = {
    image = "${serviceName}:latest";
    imageFile = piRoamImage;
    pull = "never";
    autoStart = true;
    user = "${toString user.uid}:${toString userGid}";
    volumes = [
      "${hostDataDir}:${containerDataDir}"
      "${piRoamHostPlugin}:${hostPluginDir}:ro"
    ];
    # Pi Roam listens only on loopback; host networking lets host nginx reach
    # 127.0.0.1:8799 without publishing a container-side port.
    extraOptions = [
      "--network=host"
    ];
  };

  # Plain HTTP vhost. Pi Roam treats allowed host names as HTTPS origins, so
  # requests enter over loopback through the local relay contributed above.
  services.nginx.virtualHosts.${serviceDomain} = {
    locations."/" = {
      proxyPass = "http://127.0.0.1:8799";
      proxyWebsockets = true;
      recommendedProxySettings = false;
      extraConfig = ''
        proxy_set_header Host 127.0.0.1:8799;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Pi-Roam-Relay homelab-pi-roam;
        proxy_pass_header Authorization;
      '';
    };
  };

}
