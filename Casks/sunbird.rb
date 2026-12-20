cask "sunbird" do
  version "2026.12.17.1810-f215d3acb"
  sha256 "55ad2b7d92a4af823c5b495f2f564df0b00b3165f71b410580b815875d8236eb"

  url "https://assets.sunbird.tools/plugins/sunbird-macos.sh"
  name "Sunbird"
  desc "Plugin loader for Discord Phoenix"
  homepage "https://sunbird.tools/"

  livecheck do
    url "https://assets.sunbird.tools/version.json"
    strategy :json do |json|
      json["loader"]
    end
  end

  depends_on cask: "stek29/dotfiles/discord-phoenix"
  depends_on macos: :ventura
  container type: :naked

  # The installer writes a launcher that runs an ad-hoc signed copy of Discord Phoenix with
  # Sunbird's loader injected. It only accepts /Applications or ~/Applications.
  postflight_steps do
    mkdir_p "{{appdir}}/Sunbird.app"
    run "/bin/sh",
        args:           [
          "-c",
          'HOME="$(eval echo "~$(/usr/bin/id -un)")" exec /bin/sh "$@"',
          "sh",
          "{{staged_path}}/sunbird-macos.sh",
          "--launcher-only",
          "{{appdir}}/Discord Phoenix.app",
        ],
        env:            { "SUNBIRD_APP" => "{{appdir}}/Sunbird.app" },
        network_access: true,
        writable_paths: ["~/Library/Application Support/Sunbird"]
  end

  uninstall trash: "#{appdir}/Sunbird.app"

  zap trash: [
    "~/Library/Application Support/Sunbird",
    "~/Library/LaunchAgents/tools.sunbird.launcher.plist",
  ]
end
