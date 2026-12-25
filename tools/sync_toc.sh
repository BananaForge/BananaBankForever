#!/bin/sh
# Haelt die TOC-Dateien synchron: BananaBank.toc (1.12er Client, Interface 11200) ist die Vorlage;
# BananaBank_Mainline.toc und BananaBank_Camelot.toc (Forever, Interface 16001) werden daraus erzeugt.
cd "$(dirname "$0")/../BananaBank" || exit 1
for suf in Mainline Camelot; do
  sed 's/^## Interface: .*/## Interface: 16001/' BananaBank.toc > "BananaBank_${suf}.toc"
done
echo "TOC-Dateien aktualisiert"
