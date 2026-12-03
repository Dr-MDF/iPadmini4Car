#!/bin/sh
# iPadmini4Car by Dr.MDF - MIT License
# Give root SSH access with the Mac's key, and turn off SSH password logins.
# After this, SSH (USB or Wi-Fi) accepts only the key, so the short mobile
# password can no longer be used to log in over the network.
# Run once as root:  sudo sh ssh-keyonly.sh
set -e
if [ "$(id -u)" != "0" ]; then echo "Run as root: sudo sh $0"; exit 1; fi

ROOTHOME=$(eval echo ~root)
mkdir -p "$ROOTHOME/.ssh"
cp /var/jb/var/mobile/.ssh/authorized_keys "$ROOTHOME/.ssh/authorized_keys"
chown -R root:wheel "$ROOTHOME/.ssh"
chmod 700 "$ROOTHOME/.ssh"
chmod 600 "$ROOTHOME/.ssh/authorized_keys"
echo "root key installed in $ROOTHOME/.ssh"

CFG=/var/jb/etc/ssh/sshd_config
cp "$CFG" "$CFG.bak-before-keyonly"
sed -i -e '/^[[:space:]]*PermitRootLogin/d' \
    -e '/^[[:space:]]*PasswordAuthentication/d' \
    -e '/^[[:space:]]*KbdInteractiveAuthentication/d' \
    -e '/^[[:space:]]*ChallengeResponseAuthentication/d' "$CFG"
cat >> "$CFG" <<'EOF'
PermitRootLogin prohibit-password
PasswordAuthentication no
KbdInteractiveAuthentication no
EOF
echo "sshd: key-only logins configured (backup: $CFG.bak-before-keyonly)"
echo "Done. New SSH connections now use the key only."
