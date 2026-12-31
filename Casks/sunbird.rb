cask "sunbird" do
  version "0.9.0"
  sha256 "3bb7cd4b37812bad18fde39ea72d72c21ebdc687eb014553726455af035a05a1"

  url "https://raw.githubusercontent.com/sunbird-tools/sunbird/v#{version}/scripts/sunbird-macos.sh"
  name "Sunbird"
  desc "Plugin loader for Discord Phoenix"
  homepage "https://sunbird.tools/"

  livecheck do
    url "https://github.com/sunbird-tools/sunbird"
    strategy :github_latest
  end

  auto_updates true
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
