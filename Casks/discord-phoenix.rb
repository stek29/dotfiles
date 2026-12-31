cask "discord-phoenix" do
  arch arm: "arm64", intel: "x64"

  version "2.0.102170"
  sha256 arm:   "7899e28d4deeb34a2382c777e67c19bba81bc34ec0172c85ddcd1ccc6b6391de",
         intel: "234f767644a9ce518269632150fdf7acabbeed16bff194089d10cebfd806caba"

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
