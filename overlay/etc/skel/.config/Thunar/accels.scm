; Thunar keyboard shortcuts (GTK accel map). Ctrl+, opens Preferences; h goes
; to the parent folder (j, k and l in the file list: mbp-conf's vim-keys.css);
; Space previews the selected file (the Preview action in uca.xml); Backspace
; moves to the trash as Delete does, which the MacBook lacks (it was Back, still
; on Alt+Left). New keys here reach installed systems through mbp-conf.
(gtk_accel_path "<Actions>/ThunarWindow/preferences" "<Primary>comma")
(gtk_accel_path "<Actions>/ThunarWindow/open-parent" "h")
(gtk_accel_path "<Actions>/ThunarActions/uca-action-1731900000000003-3" "space")
(gtk_accel_path "<Actions>/ThunarStandardView/back-alt1" "")
(gtk_accel_path "<Actions>/ThunarActionManager/trash-delete-2" "BackSpace")
