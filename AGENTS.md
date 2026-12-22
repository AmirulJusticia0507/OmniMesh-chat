# Agent Task Workflow

## Wajib untuk setiap task agent

Setiap agent yang mengerjakan task di repo ini wajib:

1. Menyelesaikan perubahan task dan memeriksa diff yang dibuat.
2. Membuat commit tersendiri untuk task tersebut dengan pesan commit yang jelas.
3. Push commit ke branch task/branch kerja yang sedang digunakan.
4. Melaporkan hash commit, branch yang di-push, ringkasan perubahan, serta kendala push jika ada.

Jangan memasukkan perubahan tidak terkait milik pihak lain ke dalam commit. Jika push gagal karena autentikasi, branch protection, konflik remote, atau pembatasan lingkungan, jangan mengklaim task selesai; laporkan kegagalan dan alasan persisnya.

## Aturan branch

- Gunakan branch task tersendiri bila tersedia alur branch untuk agent.
- Jangan force-push atau menulis ulang riwayat remote.
- Hindari beberapa agent mengubah file yang sama tanpa koordinasi.
- Integrasi ke `main` mengikuti kebijakan review repo; kewajiban push task tidak berarti agent boleh melewati review atau merge gate.

## Sebelum melaporkan selesai

- Pastikan commit hanya memuat perubahan task.
- Periksa status working tree dan pastikan perubahan yang dibuat sudah masuk commit.
- Laporkan verifikasi yang benar-benar dijalankan. Jangan menyatakan tes lulus jika tidak dijalankan.
