# Chọn 4 baseline cho lưới chính

> Người chốt: A1 (Hiếu) cùng A5 (Hồ Đạt). Cấu hình nằm ở `cfg.baselines` trong `config/config.m`.

## Kết luận

Lưới chính dùng 4 baseline: **mean5, gauss, median, wiener**.

Còn **mean3, butter, notch** chỉ chạy ở M1, không đưa vào lưới chính (lý do ở mục 3).

## 1. Vì sao chọn 4 bộ lọc này

Mỗi bộ đại diện cho một kiểu lọc khác nhau, để trả lời Q1 (lọc thông thấp thuần túy khử nhiễu được đến đâu và làm hỏng vân thế nào):

| Baseline | Kiểu lọc | Vai trò trong so sánh |
|---|---|---|
| mean5 | Tuyến tính, trung bình đều | Mốc "làm mờ mạnh", cho thấy rõ cái giá phải trả ở cấu trúc vân |
| gauss | Tuyến tính, trọng số Gaussian | Mốc thông thấp chuẩn, mượt hơn trung bình |
| median | Phi tuyến | Đối chứng cho nhiễu muối tiêu (báo cáo mục 2.1) |
| wiener | Thích nghi theo thống kê cục bộ | Mốc "thông minh" nhất trong nhóm cổ điển |

## 2. Số liệu chọn (trung bình trên 10 ảnh tuning)

**M1** (nhiễu AWGN, muối tiêu, speckle, 3 mức mỗi loại):

| Bộ lọc | PSNR | SSIM | F1 |
|---|---|---|---|
| noisy (không lọc) | 18,40 | 0,686 | 0,592 |
| median | 24,63 | 0,872 | 0,839 |
| gauss | 23,40 | 0,854 | 0,830 |
| mean3 | 23,89 | 0,865 | 0,827 |
| butter | 21,97 | 0,792 | 0,778 |
| mean5 | 19,81 | 0,658 | 0,753 |
| wiener | 20,63 | 0,714 | 0,738 |
| notch | 18,32 | 0,682 | 0,586 |

**M2** (đủ 6 loại nhiễu):

| Bộ lọc | PSNR | SSIM | F1 |
|---|---|---|---|
| noisy (không lọc) | 19,13 | 0,676 | 0,580 |
| median | 22,12 | 0,767 | 0,713 |
| gauss | 21,40 | 0,752 | 0,709 |
| mean5 | 18,79 | 0,582 | 0,626 |
| wiener | 19,58 | 0,638 | 0,625 |

Số của M1 và M2 không so trực tiếp với nhau vì tập nhiễu khác nhau.

## 3. Vì sao không đưa vào lưới chính

- **mean3:** gần như trùng gauss (F1 0,827 so với 0,830), thêm vào chỉ làm lưới dài hơn. mean5 được giữ vì làm mờ mạnh hơn, cho thấy rõ đánh đổi ở Q1. (Lưu ý: mean3 thật ra tốt hơn mean5, nên khi viết báo cáo cần nói rõ đây là chủ ý.)
- **butter** (Butterworth thông thấp toàn cục): lọc toàn ảnh nên không giữ được vân, kết quả kém hơn gauss. Dùng để minh họa Q1 ở M1.
- **notch:** chỉ có tác dụng với nhiễu tuần hoàn, với các nhiễu khác gần như không đổi (F1 0,586 so với 0,592 của ảnh nhiễu).

## 4. Điều cần nói trong báo cáo

- Baseline mạnh nhất hiện tại là **median và gauss** (F1 ≈ 0,71 ở M2). Đây là ngưỡng các bộ lọc chính phải so với.
- Với nhiễu **nền không đều** và **tuần hoàn**, baseline gần như không giúp ích (nền: ảnh nhiễu F1 0,884, cao hơn cả median 0,853). Đây là chỗ lọc ngữ cảnh có cơ hội thắng.
- Nếu muốn đổi baseline: sửa `cfg.baselines`, ghi lý do vào file này và báo A1 **trước khi đóng băng cấu hình**.
