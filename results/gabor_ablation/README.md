# Ablation Gabor (A6)

- Chạy lại trên MATLAB (từ thư mục `experiments/`): `exp_gabor_test_ablation` rồi `exp_gabor_test_ablation('tuning')`.
- `test_XX.csv`, `tuning_XX.csv`: mỗi dòng là một lần lọc. `summary_*.csv`: trung bình.
- Số trong thư mục này chạy bằng GNU Octave 8.4 với các hàm thay thế Image Processing Toolbox. Trên tuning, F1 trung bình lệch MATLAB (`gabor_tune/tune.csv`) không quá 0,004. Chuỗi nhiễu ngẫu nhiên khác MATLAB.
- Cấu hình gốc lấy từ `config/config.m` (`cfg.frozen` vẫn là `false` lúc chạy).
- Chỉ dùng để báo cáo, không dùng để chọn tham số.
