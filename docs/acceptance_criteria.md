# Tiêu chí nghiệm thu (ngưỡng số cụ thể)

> Người chốt: A1 (Hiếu). Ngưỡng lấy từ kết quả baseline thực tế ở M2 (10 ảnh tuning, 1.440 lượt lọc). Các mức dưới đây là **đề xuất**, cả nhóm xem lại trước khi đóng băng cấu hình.

## Mốc tham chiếu (từ M2)

| | PSNR | SSIM | F1 minutiae |
|---|---|---|---|
| Ảnh nhiễu (không lọc) | 19,13 | 0,676 | 0,580 |
| Baseline tốt nhất (median) | 22,12 | 0,767 | 0,713 |

Hiện trạng ba họ lọc chính (M2): FIR-W F1 0,342, Gabor F1 0,500, STFT F1 0,283. **Cả ba đều thấp hơn ảnh nhiễu**, cần sửa trước khi chạy test.

## Mức tối thiểu (bắt buộc)

- `run_all('FINAL')` chạy suốt trên tập test, **0 lượt lọc bị lỗi**.
- Có ít nhất 3 baseline và FIR-W hoàn chỉnh.
- Ít nhất 4 loại nhiễu × 3 mức, ít nhất 20 ảnh test.
- Có PSNR, SSIM và F1 minutiae. Trả lời được Q1 bằng số liệu.
- **FIR-W đạt F1 trung bình ≥ 0,58** (không tệ hơn ảnh nhiễu) và PSNR ≥ 19,1 dB.

## Mức tốt (mục tiêu của nhóm)

- Đủ ba họ lọc (FIR-W, Gabor, STFT), 6 loại nhiễu × 3 mức, 30 ảnh test.
- Ablation đủ 5 mục: cửa sổ × N, số hướng, W và bậc Butterworth, có/không chuẩn hóa và ROI, oracle so với ước lượng.
- NFIQ2 trước/sau trên ảnh thật FVC2004.
- Có trung bình ± độ lệch chuẩn và kiểm định cặp Wilcoxon cho các cặp quan trọng.
- Trả lời đủ Q1, Q2, Q3 bằng số liệu.
- **Ít nhất một họ lọc chính đạt F1 trung bình ≥ 0,71** (ngang median), hoặc thắng baseline tốt nhất ở ít nhất một loại nhiễu với p < 0,05.

## Mức mở rộng (nếu còn thời gian)

- Mốc tham chiếu học sâu (pyfing).
- Bộ trích minutiae độc lập.
- Chọn bộ lọc theo chất lượng ảnh.
- Thử trên ảnh mất vùng của SOCOFing.

## Lưu ý

- Nếu cuối cùng không họ lọc nào thắng baseline, **vẫn hoàn thành** miễn là báo cáo giải thích trung thực nguyên nhân bằng số liệu. Đề tài là so sánh, không bắt buộc bộ lọc mới phải thắng.
- Tham số chỉ chỉnh trên tuning, đóng băng (`cfg.frozen = true`, tag `freeze`) rồi mới chạy test. Không chỉnh gì trên test.
- PSNR và SSIM thiên vị bộ lọc làm mờ nên không dùng đơn lẻ, luôn xem cùng F1.
