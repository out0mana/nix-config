{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
}:

let
  build = "202612211633";
  nodeVersion = "v26.15.1";
  piEnvVersion = "1.10.0-build.${build}";
  baseUrl = "https://dl.earendil.com/pi-roam/stable/files";

  roamTar = fetchurl {
    url = "${baseUrl}/pi-roam-${build}.tar.gz";
    sha256 = "2cdf2cf46eb96694ec51419f9534ada349438ea649ede76ee091a9e57dd31c22";
  };

  # The release ships a matching Node runtime (with the esbuild binary beside it).
  nodeTar = fetchurl {
    url = "${baseUrl}/node-${nodeVersion}-esbuild-0.28.2-linux-x64-atomic-5d56a4356945d72d0279f4c3.tar.gz";
    sha256 = "5d56a4356945d72d0279f4c3639103a393dd7d19750bddb0033239e29a54c8bf";
  };

  piEnvTar = fetchurl {
    url = "${baseUrl}/pi-env-${piEnvVersion}-linux-x64.tar.gz";
    sha256 = "e2b0001a9c69326fdc62dcfbbf41bd8147928091185263be1d7495d945791b5b";
  };
in
stdenv.mkDerivation {
  pname = "pi-roam";
  version = build;
  src = roamTar;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = lib.optionals stdenv.isLinux [ stdenv.cc.cc.lib ];

  dontBuild = true;

  unpackPhase = ''
    runHook preUnpack

    mkdir src node pi-env
    tar -xzf $src -C src
    tar -xzf ${nodeTar} -C node
    tar -xzf ${piEnvTar} -C pi-env

    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/pi-roam $out/bin
    cp -a src/. $out/lib/pi-roam/
    cp -a node $out/lib/node

    mkdir -p $out/lib/pi-roam/pi-env
    cp -a pi-env/pi-env-linux-x64 $out/lib/pi-roam/pi-env/

    # The layout the release expects: <build>/node points at the Node runtime,
    # and the pi-env package's bin symlink already points at <build>/pi-env.
    ln -s $out/lib/node $out/lib/pi-roam/node

    chmod +x \
      $out/lib/node/bin/node \
      $out/lib/node/bin/esbuild \
      $out/lib/pi-roam/pi-env/pi-env-linux-x64/pi-env

    makeWrapper $out/lib/node/bin/node $out/bin/pi-roam \
      --add-flags "$out/lib/pi-roam/node_modules/@earendil-works/pi-roam/dist/pi-roam.js"

    runHook postInstall
  '';

  meta = {
    description = "Pi Roam - a self-hosted agent platform";
    homepage = "https://pi.dev";
    license = lib.licenses.mit;
    mainProgram = "pi-roam";
    platforms = [ "x86_64-linux" ];
  };
}
