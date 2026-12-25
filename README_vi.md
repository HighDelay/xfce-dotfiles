# XFCE Dotfiles
[English](README.md) | **Tiếng Việt**

Cấu hình XFCE của mình cho Arch Linux, dựa trên [dotfiles Hyprland/bspwm](https://github.com/HighDelay/dotfiles). Vẫn giữ tông màu đỏ, hình nền, menu Rofi, config Kitty và hầu hết phím tắt.

![Giao diện mặc định](screenshots/crimson-dark.jpg)

Giao diện mặc định. Đổi hình nền thì màu cũng đổi theo:

| Hình nền tím, chế độ tối | Cùng hình nền, chế độ sáng |
| --- | --- |
| ![Hình nền tím, chế độ tối](screenshots/purple-dark.jpg) | ![Cùng hình nền, chế độ sáng](screenshots/purple-light.jpg) |
| **Hình nền xanh, chế độ tối** | **Menu ứng dụng Rofi** |
| ![Hình nền xanh, chế độ tối](screenshots/green-dark.jpg) | ![Menu ứng dụng Rofi](screenshots/rofi.jpg) |

## Cài đặt

Chạy bằng user thường, từ TTY hoặc phiên khác không phải XFCE (XFCE sẽ ghi đè cài đặt khi thoát):

```shell
git clone https://github.com/HighDelay/xfce-dotfiles/
cd xfce-dotfiles
bash install.sh --dry-run
bash install.sh
```

Script sẽ cập nhật hệ thống, cài các gói trong [`packages.txt`](packages.txt) cài zsh với oh-my-zsh rồi copy configs, và copy hình nền vào `~/Pictures/Wallpapers`. File cũ được sao lưu trong `~/.local/state/xfce-dotfiles/backups/`.

```shell
bash install.sh --configs-only    # Chỉ copy configs
bash install.sh --packages-only   # Chỉ cài gói và oh-my-zsh
bash uninstall.sh                 # Hoàn tác lần cài gần nhất
```

Khởi động bằng `startx`, hoặc chọn **Xfce Session** trong display manager.

## Giao diện

* **GTK và viền cửa sổ:** Crimson-Rose, dựa trên [Orchis](https://github.com/vinceliuice/Orchis-theme) (có sẵn trong repo)
* **Màu theo hình nền:** đổi hình nền trong Settings > Desktop thì màu của cả desktop đổi theo (matugen). Nút mặt trời/mặt trăng trên panel hoặc `Super+Shift+T` để chuyển sáng/tối. Muốn luôn giữ màu đỏ: `~/.config/xfce4/scripts/colors.sh crimson`
* **Icon:** Papirus-Dark, thư mục màu đỏ
* **Con trỏ:** Capitaine Cursors (light)
* **Dock:** plank-reloaded (AUR), theme Crimson-Rose
* **Terminal:** zsh với oh-my-zsh, autosuggestions, syntax highlighting, completions và prompt Powerlevel10k (chạy `p10k configure` để đổi kiểu)
* **Trong suốt, blur và animation:** picom (`~/.config/picom/picom.conf`), thay cho compositor của XFCE

Bảng phím tắt và các lưu ý khác: [README tiếng Anh](README.md#shortcuts).
