# Install with:
#   brew tap moneytosms/mochi https://github.com/moneytosms/mochi
#   brew install --cask mochi
cask "mochi" do
  version :latest
  sha256 :no_check

  url "https://github.com/moneytosms/mochi/releases/latest/download/Mochi.dmg"
  name "Mochi"
  desc "Cute menu bar break buddy for your eyes, neck and legs"
  homepage "https://github.com/moneytosms/mochi"

  depends_on macos: ">= :sonoma"

  app "Mochi.app"

  # Mochi isn't notarized yet, so clear the quarantine flag to let it open.
  postflight do
    system_command "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "#{appdir}/Mochi.app"]
  end

  uninstall quit: "dev.moneytosms.mochi"

  zap trash: [
    "~/Library/Preferences/dev.moneytosms.mochi.plist",
  ]
end
