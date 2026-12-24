# M2 · Ảnh hưởng của chuẩn hóa và vùng vân tay

**Mai Phước Thành Đạt · A2 · Nhóm FlyDuo**

**Kết quả đối chiếu trên 10 ảnh tuning DB4_B.** Bảng điểm do Python tính theo cấu hình `main 2b3b8d7`. Phần kiểm tra tiền xử lý dùng GNU Octave với các hàm tương thích. Chưa xác nhận toàn bộ thí nghiệm bằng MATLAB. Kết quả FINAL trên 30 ảnh test được báo cáo riêng.

## Mục tiêu và cách thực hiện

Thí nghiệm kiểm tra ảnh hưởng của chuẩn hóa độ sáng, độ tương phản và lựa chọn vùng có đường vân (ROI) đối với chất lượng ảnh sau lọc. Khi tắt ROI, bộ lọc xử lý toàn ảnh. Nếu vẫn bật chuẩn hóa, thuật toán tính trung bình và độ lệch chuẩn trên toàn ảnh.

Mỗi cấu hình dùng cùng 10 ảnh, 6 loại nhiễu, 3 mức nhiễu và 7 bộ lọc. Với mỗi ảnh và điều kiện nhiễu, cả bốn cấu hình dùng cùng seed và cùng vùng chấm điểm. Tổng cộng có 5.040 lượt lọc và 720 lượt đối chiếu ảnh nhiễu chưa lọc.

## Kết quả

| Cấu hình | Chuẩn hóa | ROI xử lý | PSNR (dB) | SSIM | F1 |
|---|---|---|---:|---:|---:|
| `full` | Bật | Bật | 20,15 ± 0,37 | 0,7140 ± 0,0225 | 0,6276 ± 0,0270 |
| `no_norm` | Tắt | Bật | 20,02 ± 0,68 | 0,6889 ± 0,0385 | 0,6098 ± 0,0362 |
| `no_roi` | Bật | Tắt | 19,68 ± 0,35 | 0,7135 ± 0,0246 | 0,6334 ± 0,0289 |
| `both_off` | Tắt | Tắt | 19,79 ± 0,43 | 0,6812 ± 0,0415 | 0,6095 ± 0,0358 |

Mỗi ô ghi trung bình ± độ lệch chuẩn mẫu giữa 10 ảnh. Mỗi ảnh đóng góp một giá trị trung bình của 126 lượt lọc trong từng cấu hình. Mốc chưa lọc (`noisy`) được thống kê riêng.

## Nhận xét

- Khi bật cả hai bước, PSNR đạt 20,15 dB và SSIM đạt 0,7140, cao nhất trong bốn cấu hình. So với tắt cả hai, PSNR tăng 0,36 dB và SSIM tăng 0,0328.
- Khi giữ chuẩn hóa và tắt ROI, F1 đạt mức cao nhất là 0,6334. Khi bật cả hai, F1 đạt 0,6276. Do đó, cấu hình dẫn đầu về độ tương đồng ảnh chưa đạt F1 cao nhất.
- Mỗi cấu hình dùng ảnh trước khi thêm nhiễu của chính cấu hình đó làm tham chiếu. F1 đo mức khớp điểm đặc trưng với tham chiếu. Kết quả trên 10 ảnh tổng hợp chưa cho biết độ chính xác nhận dạng trên ảnh chụp từ cảm biến.

## Các bảng đi kèm

| Tệp | Nội dung |
|---|---|
| [overall.csv](reference/overall.csv) | Trung bình và độ lệch chuẩn của bốn cấu hình |
| [paired_deltas.csv](reference/paired_deltas.csv) | Chênh lệch giữa cấu hình đầy đủ và từng cấu hình còn lại theo bộ lọc |
| [summary_by_filter.csv](reference/summary_by_filter.csv) | Điểm theo bộ lọc và mốc ảnh nhiễu chưa lọc |
| [summary_by_noise.csv](reference/summary_by_noise.csv) | Điểm theo loại nhiễu và bộ lọc |
| [raw_reference.csv](reference/raw_reference.csv) | 5.760 dòng đo, gồm 5.040 lượt lọc và 720 mốc chưa lọc |
| [octave_preprocessing.csv](octave_preprocessing.csv) | 40 dòng kiểm tra mức xám, độ lệch chuẩn, tỷ lệ vùng xử lý và vùng chấm điểm |
