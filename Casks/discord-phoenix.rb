cask "discord-phoenix" do
  arch arm: "arm64", intel: "x64"

  version "2.0.101652"
  sha256 arm:   "d92a1b7876cbd16f6d8b67c143783d39511862d5490fb4c549039a0d363b8c97",
         intel: "79ad85fcc579b68a5c0345f4f8d6028380632f56a20d424d044518c353a3b616"

  url "https://stable.dl2.discordapp.net/distro/phoenix/stable/osx/#{arch}/#{version}/full.distro"
  name "Discord Phoenix"
  desc "Native Discord client in early access"
  homepage "https://discord.com/"

  # Follows the newest build Sunbird supports, which can trail Discord's own latest.
  livecheck do
    url "https://assets.sunbird.tools/discord.json"
    strategy :json do |json|
      json.dig("distros", "macos-aarch64", "version")
    end
  end

  depends_on formula: "brotli"
  depends_on macos: :ventura
  container type: :naked

  app "Discord.app", target: "Discord Phoenix.app"

  preflight_steps do
    run "{{HOMEBREW_PREFIX}}/bin/brotli",
        args: ["-d", "-o", "{{staged_path}}/full.tar", "{{staged_path}}/full.distro"]
    run "/usr/bin/tar",
        args: ["-xf", "{{staged_path}}/full.tar", "-C", "{{staged_path}}", "--strip-components=1",
               "files/Discord.app"]
    remove ["full.tar", "full.distro"]
  end

  zap trash: "~/Library/Application Support/libdiscord"
end
