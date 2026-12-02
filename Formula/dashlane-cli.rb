require "language/node"

class DashlaneCli < Formula
  desc "Command-line interface for Dashlane"
  homepage "https://dashlane.com"
  url "https://github.com/Dashlane/dashlane-cli/archive/refs/tags/v6.2649.1.tar.gz"
  sha256 "50834d7973457d30679ab217aec83d15cd33eb8c762eeafa38217230373b0663"
  license "Apache-2.0"

  livecheck do
    url :stable
    strategy :github_latest
  end

  option "with-corepack", "Use yarn from corepack instead of installing it"

  depends_on "node@24" => :build

  # Needed for node-gyp packages
  depends_on "python" => :build
  depends_on "python-setuptools" => :build

  depends_on "yarn" if !build.with?("corepack")
  depends_on "corepack" if  build.with?("corepack")

  on_macos do
    # macos 12+ only
    depends_on macos: :monterey
  end

  def install
    ENV["COMMIT_HASH"] = "10496410c63e64e19f09f38e38aa0c43156772e1"
    Language::Node.setup_npm_environment
    platform = OS.linux? ? "linux" : "macos"
    system "yarn", "set", "version", "4.5.1"
    system "yarn", "install", "--frozen-lockfile"
    # pkg's Node binaries are built without the inspector module; playwright-core only
    # uses it for inspector.url() (debugger detection), so fall back to a stub
    inreplace "node_modules/playwright-core/lib/coreBundle.js",
      'inspector = __toESM(require("inspector"));',
      'inspector = __toESM((() => { try { return require("inspector"); } ' \
      "catch { return { url: () => undefined }; } })());"
    system "yarn", "run", "build"
    # playwright-core loads browsers.json via a computed path that pkg can't detect,
    # so register it explicitly as a pkg asset (paths are relative to dist/)
    dist_pkg = JSON.parse(File.read("dist/package.json"))
    dist_pkg["pkg"]["assets"] << "../node_modules/playwright-core/browsers.json"
    File.write("dist/package.json", JSON.pretty_generate(dist_pkg))
    system "yarn", "workspaces", "focus", "--production"
    system "yarn", "dlx", "@yao-pkg/pkg@6.25.0", "./dist",
      "-t", "node24-#{platform}-#{Hardware::CPU.arch}", "-o", "bin/dcli",
      "--no-bytecode", "--public", "--public-packages", "tslib,thirty-two,node-hkdf-sync,vows"
    bin.install "bin/dcli"
  end

  test do
    # Test cli version
    assert_equal version.to_s, shell_output("#{bin}/dcli --version").chomp
  end
end
