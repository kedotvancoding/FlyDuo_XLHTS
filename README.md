### 1. Cấu trúc module đánh giá (`src/eval/`)
* `evalQuality.m`: Tính các chỉ số chất lượng ảnh tái tạo (**PSNR**, **SSIM**) trên vùng tiền cảnh (`mask`) từ cặp ảnh xám chuẩn hóa `double`.
* `postprocess.m`: Nhị phân hóa, làm mảnh xương vân (thinning) và trích xuất ma trận đặc trưng minutiae dạng `[x, y, theta, type]`.
* `matchMinutiae.m`: So khớp tập minutiae ảnh sau xử lý với ảnh tham chiếu theo ngưỡng khoảng cách và góc lệch, trả về **Precision**, **Recall**, **F1-score**.
* `runNFIQ2.m` & `runNFIQ2Batch.m`: Gọi công cụ **NIST NFIQ 2** qua CLI để chấm điểm chất lượng vân tay đơn lẻ và hàng loạt (xuất `table`).
* `evalStats.m`: Tổng hợp thống kê mô tả (`mean`, `std`, `median`, `IQR`) và kiểm định phi tham số **Wilcoxon signed-rank** giữa các phương pháp lọc/tăng cường.
* `plotEvalResults.m`: Vẽ biểu đồ phân bố/so sánh chỉ số (boxplot, bar chart) và xuất bảng tổng hợp phục vụ báo cáo M3.

### 2. Hướng dẫn chạy kiểm thử và thực nghiệm M3
1. **Cấu hình NIST NFIQ 2**: Đảm bảo `nfiq2` đã có trong biến môi trường `PATH` hệ thống (hoặc khai báo đường dẫn trong file cấu hình tại `config/`).
2. **Chạy Unit Test** (kiểm tra toàn bộ pipeline đánh giá):
   ```matlab
   addpath(genpath('src'));
   addpath('tests');
   test_eval
