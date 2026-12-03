% RUNNFIQ2 Cham diem chat luong anh van tay bang cong cu NFIQ2 v2.3.0 (CLI).
% Chu ky: score = runNFIQ2(I, params)
% Dau vao:
%   I      : ma tran anh xam double HxW thang [0, 1] hoac duong dan file anh (char/string)
%   params : struct cau hinh cfg.eval.nfiq2 (params.exe: duong dan nfiq2.exe;
%            de trong '' se tu tim trong PATH hoac thu muc cai dat mac dinh)
% Dau ra:
%   score  : scalar double trong [0, 100] (diem cang cao chat luong cang tot),
%            hoac NaN neu anh loi / chua cai NFIQ2
% Nguoi phu trach: A8 - Le Duc

function score = runNFIQ2(I, params)
    score = NaN;

    if nargin < 2 || isempty(params)
        params = struct('exe', '');
    end

    if isfield(params, 'exe') && ~isempty(params.exe)
        exeCmd = char(params.exe);
    else
        winDefault = 'C:\Program Files\NFIQ 2\bin\nfiq2.exe';
        if isfile(winDefault)
            exeCmd = winDefault;
        else
            exeCmd = 'nfiq2';
        end
    end

    % Xac dinh duong dan file anh dau vao
    if ischar(I) || isstring(I)
        imgPath = char(I);
        if ~isfile(imgPath)
            error('runNFIQ2:FileNotFound', 'Khong tim thay file anh: %s', imgPath);
        end
    else
        img = double(I);
        if size(img, 3) == 3
            img = rgb2gray(img);
        end
        imgU8 = im2uint8(min(max(img, 0), 1));

        % Ghi file tam PNG chuan 500 DPI (500 / 0.0254 ~= 19685 px/m)
        imgPath = [tempname, '.png'];
        resPerMeter = round(500 / 0.0254);
        imwrite(imgU8, imgPath, 'png', ...
            'ResolutionUnit', 'meter', ...
            'XResolution', resPerMeter, ...
            'YResolution', resPerMeter);
        cleanupObj = onCleanup(@() deleteTempFile(imgPath)); %#ok<NASGU>
    end

    % Goi lenh CLI NFIQ2 v2.3.0 (-F: bo qua canh bao thieu metadata DPI)
    if isfile(exeCmd)
        cmd = sprintf('"%s" -F "%s"', exeCmd, imgPath);
    else
        cmd = sprintf('%s -F "%s"', exeCmd, imgPath);
    end

    [status, rawOut] = system(cmd);
    if status ~= 0
        warning('runNFIQ2:ExecFailed', ...
            'Loi chay NFIQ2 (ma %d): %s', status, strtrim(rawOut));
        return;
    end

    % Phan tich dau ra CSV cua NFIQ2 v2.3.0 (lay dung cot QualityScore)
    score = parseNFIQ2Csv(rawOut);
end

function score = parseNFIQ2Csv(rawOut)
    score = NaN;
    txt = strrep(rawOut, char(13), '');
    lines = strsplit(txt, char(10));
    lines = lines(~cellfun(@(s) isempty(strtrim(s)), lines));
    if isempty(lines)
        return;
    end

    % Tim dong tieu de chua cot 'QualityScore'
    hdrIdx = 0;
    qCol = 0;
    for k = 1:numel(lines)
        cols = splitCsvLine(lines{k});
        idx = find(strcmpi(cols, 'QualityScore'), 1);
        if ~isempty(idx)
            hdrIdx = k;
            qCol = idx;
            break;
        end
    end

    if hdrIdx > 0 && hdrIdx < numel(lines)
        vals = splitCsvLine(lines{hdrIdx + 1});
        if numel(vals) >= qCol
            valStr = vals{qCol};
            if strcmpi(valStr, 'NA') || strcmpi(valStr, 'NaN') || isempty(valStr)
                return;
            end
            val = str2double(valStr);
            if isfinite(val) && val >= 0 && val <= 100
                score = val;
            end
        end
        return;
    end

    % Du phong neu dau ra chi la 1 con so duy nhat
    val = str2double(strtrim(lines{end}));
    if isfinite(val) && val >= 0 && val <= 100
        score = val;
    end
end

function fields = splitCsvLine(line)
    fields = {};
    inQuotes = false;
    buf = '';
    for k = 1:length(line)
        ch = line(k);
        if ch == '"'
            inQuotes = ~inQuotes;
        elseif ch == ',' && ~inQuotes
            fields{end+1} = strtrim(buf); %#ok<AGROW>
            buf = '';
        else
            buf(end+1) = ch; %#ok<AGROW>
        end
    end
    fields{end+1} = strtrim(buf);
end

function deleteTempFile(filepath)
    if isfile(filepath)
        delete(filepath);
    end
end
