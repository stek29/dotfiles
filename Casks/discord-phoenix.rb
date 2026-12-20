cask "discord-phoenix" do
  arch arm: "arm64", intel: "x64"

  version "2.0.101321"
  sha256 arm:   "ba983368bb65394683e5b7fcad5e15800ddbc1ef2a480c165199131518e33e93",
         intel: "4b7bda5c9f86b165516be215a93a03f2da20d7cc6fad0c907c920e824c541662"

  url "https://stable.dl2.discordapp.net/distro/phoenix/stable/osx/#{arch}/#{version}/full.distro"
  name "Discord Phoenix"
  desc "Native Discord client in early access"
  homepage "https://discord.com/"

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
