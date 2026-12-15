# Điều khoản dữ liệu

TUẦN 1

**I. Cách đọc license socofing fvc**
-Được phép làm gì? (thường đi với: may, permitted, freely available for)
-Bị cấm làm gì? (not, prohibited, only, no)
-Điều kiện đi kèm? (provided that, must, shall, any publications ... must cite)
Đa số chủ yếu dùng đẻ nghiên cứu
ví dụ: "This dataset is provided AS IS for noncommercial not-for-profit research purposes only."
Được phép: dùng dữ liệu để nghiên cứu.
Bị cấm: dùng thương mại, dùng vì lợi nhuận, dùng ngoài nghiên cứu.
Điều kiện: tác giả không bảo hành.
được dùng. Ảnh sau khi lọc là "derivative", nên cũng nên giữ trong nhóm, không đăng công khai.

**II. Tải ảnh**
Link: http://bias.csr.unibo.it/fvc2004/download.asp
( lưu ý tải cả 4 file zip DB trong link socofing)
Link archive trên kaggle: https://www.kaggle.com/datasets/ruizgara/socofing
Do các trên kaggle các size ngang nhau nên check size phụ thuộc A7.
Đã trao đổi Ảnh với A8.

Tuần 2
**I. 10 ảnh turning và 30 ảnh test.**

10 ảnh turning lấy trong DB4 tương ứng 10 ngón ( do DB4 ảnh sạch và được phép chỉnh tham số trong 10 ảnh turning), 30 ảnh test lấy trong từ DB1, DB2, DB3.
Link: http://bias.csr.unibo.it/fvc2004/download.asp

**II. Viết prepimage**
`% Kiem thu prepImage tren anh tong hop co dap an dung (ROI that biet truoc).
% Chay: >> test_prepImage
function test_prepImage()
ok = true;
cases = {'sach', 0.0, 235; 'AWGN 0.10', 0.10, 235; 'nen toi', 0.0, 30};
for c = 1:size(cases, 1)
[img, truth] = synthetic(192, 160, cases{c,3}, cases{c,2});
[n, roi, info] = prepImage(img);
d = 2 * nnz(roi & truth) / (nnz(roi) + nnz(truth));
inRange = min(n(:)) >= 0 && max(n(:)) <= 1;
mRoi = mean(n(roi));
sRoi = std(n(roi), 1);
fprintf('[%-10s] Dice ROI=%.3f roiRatio=%.2f TB(ROI)=%.3f std(ROI)=%.3f trong[0,1]=%d\n', ...
cases{c,1}, d, info.roiRatio, mRoi, sRoi, inRange);
ok = ok && d > 0.85 && inRange && abs(mRoi - 0.5) < 0.05;
end

% Thang 0-255 va 0-1 phai cho ket qua nhu nhau
[img, ~] = synthetic(192, 160, 235, 0);
a = prepImage(img);
b = prepImage(img / 255);
same = max(abs(a(:) - b(:))) < 1e-6;
fprintf('[thang 0-255 vs 0-1 giong nhau] %d\n', same);
ok = ok && same;

% Anh phang khong duoc gay loi
n = prepImage(128 * ones(64, 64)); %#ok
fprintf('[anh phang] chay duoc\n');

if ok
disp('TAT CA DAT');
else
disp('CO MUC KHONG DAT');
end

% Xem bang mat: anh goc, ROI chong len anh, anh chuan hoa
[img, ~] = synthetic(192, 160, 235, 0.05);
[n, roi] = prepImage(img);
figure;
subplot(1,3,1); imshow(img, []); title('Goc');
subplot(1,3,2); imshow(labeloverlay(uint8(img), roi)); title('ROI');
subplot(1,3,3); imshow(n); title('Chuan hoa');
end

function [img, ell] = synthetic(h, w, bg, noise)
rng(0);
[xx, yy] = meshgrid(0:w-1, 0:h-1);
ridge = 0.5 + 0.5 * sin(2pi(xx0.9 + yy0.4) / 9);
ell = ((xx - w/2) / (w0.38)).^2 + ((yy - h/2) / (h0.40)).^2 < 1;
img = bg * ones(h, w);
img(ell) = 60 + 140 * ridge(ell);
img = img + randn(h, w) * noise * 255;
img = min(max(img, 0), 255);
end`

**FVC2004: tải được từ trang chính thức, Link dùng: http://bias.csr.unibo.it/fvc2004/download.asp ,
đã tải và giải nén OK DB1_B, DB2_B, DB3_B, DB4_B (sửa theo bộ thực tế), mỗi bộ đủ ảnh.
Quyền sử dụng: trang chính thức không nêu điều khoản sử dụng (đã đọc bởi https://awesome.ecosyste.ms/projects/github.com%2Frobertvazan%2Ffingerprint-datasets ).
Nhóm chỉ dùng cho đồ án học tập, không phân phối lại, không đưa ảnh lên Git,
và trích dẫn Maio et al., ICBA 2004.**

Chưa có xác nhận bằng văn bản về quyền đăng ảnh minh họa; chỉ dùng vài ảnh minh họa
kèm ghi nguồn, nếu cần chắc chắn sẽ hỏi giảng viên.

Lưu ý: mỗi bộ _B chỉ có 10 ngón, nên DB4 một mình không đủ 40 ngón (10 tuning + 30 test khác ngón).
Đề xuất: tôi tải thêm DB1, DB3, DB2 của FVC2004 (DB4 là ảnh tổng hợp, dùng làm ảnh sạch).

**Kết luận turning và test: Ảnh turning là ảnh tổng hợp, ảnh test là ảnh thật với kích thước khac nhau tương ứng với các DB, do đó tham số tùy chỉnh trên turning có thể chứa tối ưu cho test.**
