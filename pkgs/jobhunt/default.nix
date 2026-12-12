# Scope: jobhunt package, unattended job search that emails a digest only to its owner (every platform) | Used by: saturn
{
  lib,
  python3,
  tectonic,
  cacert,
}:
python3.pkgs.buildPythonApplication {
  pname = "jobhunt";
  version = "0.1.0";
  pyproject = true;
  src = ./.;

  build-system = [ python3.pkgs.setuptools ];
  nativeCheckInputs = [ python3.pkgs.pytestCheckHook ];
  pythonImportsCheck = [ "jobhunt" ];

  # tectonic compiles tailored resumes. The CA bundle is for Firecrawl, DeepSeek, GitHub, and SMTP.
  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [ tectonic ])
    "--set"
    "SSL_CERT_FILE"
    "${cacert}/etc/ssl/certs/ca-bundle.crt"
  ];

  meta = {
    description = "Unattended job search that emails a digest to its owner";
    mainProgram = "jobhunt";
  };
}
