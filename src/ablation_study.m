%% ABLATION_STUDY & RURAL FIELD STRESS-TEST BENCHMARK
% Compares:
%   1. Clean Clinic Baseline (CNN-Only vs. Integrated RuralVision AI)
%   2. Rural Low-Light Stress Test (Unprotected CNN vs. Quality Gate + CLAHE)
%   3. Rural Motion-Blur Stress Test (Unprotected CNN vs. Quality Gate Interception)
%   4. Uncertainty-Aware Selective Prediction Check (Confident vs. Deferred Accuracy)

clear; clc; close all;

datasetRoot  = '/MATLAB Drive/Rural vision AI/dataset';
imagesFolder = fullfile(datasetRoot, 'train_images_150');
csvPath      = fullfile(datasetRoot, 'train.csv');
modelPath    = '/MATLAB Drive/Rural vision AI/models/RuralVision_DR_Model.mat';
resultsDir   = '/MATLAB Drive/Rural vision AI/results';

if ~isfolder(resultsDir)
    mkdir(resultsDir);
end

gradeToClassName = {'no_dr','mild','moderate','severe','proliferate_dr'};

%% --- Load Model ---
data = load(modelPath);
trainedNet = data.trainedNet;
if isfield(data, 'inputSize')
    modelInputSize = data.inputSize;
else
    modelInputSize = trainedNet.Layers(1).InputSize;
end

%% --- Load Ground Truth CSV ---
T = readtable(csvPath);
idToGrade = containers.Map(T.id_code, num2cell(T.diagnosis));

imgFiles = dir(fullfile(imagesFolder, '*.png'));
fprintf('Running RuralVision AI Ablation & Field Stress-Test on %d images...\n\n', numel(imgFiles));

results = table('Size', [0 12], ...
    'VariableTypes', {'string','double','logical','double','logical','logical', ...
                      'logical','logical','logical','logical','logical','logical'}, ...
    'VariableNames', {'fileName','trueGrade','trueReferable', ...
                      'cnnGrade','cnnOnlyCorrect','integratedCorrect', ...
                      'isConfident','rawLowLightSafe','rvLowLightSafe', ...
                      'rvLowLightBlocked','rawBlurSafe','rvBlurSafe'});

motionKernel = fspecial('motion', 15, 25); % Simulates rural handheld camera shake

for i = 1:numel(imgFiles)
    fileName = imgFiles(i).name;
    idCode   = erase(fileName, '.png');

    if ~isKey(idToGrade, idCode)
        continue;
    end

    trueGrade     = idToGrade(idCode);
    trueReferable = trueGrade >= 2;

    try
        I = imread(fullfile(imagesFolder, fileName));
        if size(I,3) == 1
            I = repmat(I, [1 1 3]);
        end

        %% ==========================================================
        %  CONDITION A: CLEAN BASELINE (CNN-Only vs. Integrated)
        % ===========================================================
        [~, ~, enhancedImg] = image_quality_check(I);

        [~, ~, ~, predictedLabel] = gradcam_explain(trainedNet, enhancedImg, modelInputSize);
        predClassStr = string(predictedLabel);
        cnnGrade     = find(strcmp(gradeToClassName, predClassStr)) - 1;
        cnnReferable = cnnGrade >= 2;
        cnnOnlyCorrect = (cnnReferable == trueReferable);

        % Integrated pipeline & Uncertainty-Aware Gating
        [~, scores] = classify(trainedNet, imresize(enhancedImg, modelInputSize(1:2)));
        sortedScores  = sort(scores, 'descend');
        cnnConfidence = sortedScores(1);
        scoreMargin   = sortedScores(1) - sortedScores(2);
        isConfident   = (cnnConfidence >= 0.55) && (scoreMargin >= 0.12);

        macularExudateFlag = detectMacularExudateFlag(enhancedImg);

        if ~cnnReferable && cnnConfidence < 0.60
            integratedReferable = cnnReferable || macularExudateFlag;
        else
            integratedReferable = cnnReferable;
        end
        integratedCorrect = (integratedReferable == trueReferable);

        %% ==========================================================
        %  CONDITION B: RURAL LOW-LIGHT CAPTURE (45% Brightness Drop)
        % ===========================================================
        I_dark = uint8(double(I) * 0.45);

        % 1. Unprotected Raw CNN (No quality gate, no CLAHE)
        [rawDarkLabel, ~] = classify(trainedNet, imresize(I_dark, modelInputSize(1:2)));
        rawDarkGrade = find(strcmp(gradeToClassName, string(rawDarkLabel))) - 1;
        rawDarkRef   = rawDarkGrade >= 2;
        % Safe if it does NOT issue a false negative on a referable patient
        rawLowLightSafe = (~trueReferable) || rawDarkRef;

        % 2. RuralVision AI Pipeline (Quality Gate + CLAHE Rescue)
        qDark = runFastQualityGate(I_dark);
        if ~qDark.good
            % Quality gate safely blocks ungradable scan & requests recapture (0 silent miss)
            rvLowLightBlocked = true;
            rvLowLightSafe    = true;
        else
            rvLowLightBlocked = false;
            I_dark_rescued    = applyCLAHE(I_dark);
            [rvDarkLabel, rvScores] = classify(trainedNet, imresize(I_dark_rescued, modelInputSize(1:2)));
            rvDarkGrade = find(strcmp(gradeToClassName, string(rvDarkLabel))) - 1;
            rvDarkRef   = rvDarkGrade >= 2;
            if ~rvDarkRef && max(rvScores) < 0.60
                rvDarkRef = rvDarkRef || detectMacularExudateFlag(I_dark_rescued);
            end
            rvLowLightSafe = (~trueReferable) || rvDarkRef;
        end

        %% ==========================================================
        %  CONDITION C: RURAL MOTION-BLUR CAPTURE (Handheld Shake)
        % ===========================================================
        I_blur = imfilter(I, motionKernel, 'replicate');

        % 1. Unprotected Raw CNN
        [rawBlurLabel, ~] = classify(trainedNet, imresize(I_blur, modelInputSize(1:2)));
        rawBlurGrade = find(strcmp(gradeToClassName, string(rawBlurLabel))) - 1;
        rawBlurRef   = rawBlurGrade >= 2;
        rawBlurSafe  = (~trueReferable) || rawBlurRef;

        % 2. RuralVision AI Pipeline (Laplacian Blur Gate)
        qBlur = runFastQualityGate(I_blur);
        if ~qBlur.good
            % Quality gate catches blur & forces recapture instead of silent misdiagnosis
            rvBlurSafe = true;
        else
            [rvBlurLabel, ~] = classify(trainedNet, imresize(I_blur, modelInputSize(1:2)));
            rvBlurGrade = find(strcmp(gradeToClassName, string(rvBlurLabel))) - 1;
            rvBlurSafe  = (~trueReferable) || (rvBlurGrade >= 2);
        end

        results = [results; {string(fileName), trueGrade, trueReferable, ...
            cnnGrade, cnnOnlyCorrect, integratedCorrect, isConfident, ...
            rawLowLightSafe, rvLowLightSafe, rvLowLightBlocked, ...
            rawBlurSafe, rvBlurSafe}];

    catch ME
        fprintf('  Error on %s: %s\n', fileName, ME.message);
    end
end

%% --- Compute Summary Metrics ---
nTotal     = height(results);
nReferable = sum(results.trueReferable);

cnnOnlyAcc    = sum(results.cnnOnlyCorrect) / nTotal * 100;
integratedAcc = sum(results.integratedCorrect) / nTotal * 100;
casesFixed    = sum(~results.cnnOnlyCorrect & results.integratedCorrect);
casesHurt     = sum(results.cnnOnlyCorrect & ~results.integratedCorrect);

% Referable DR Patient Safety Rate (100% - Silent False Negative Rate)
refIdx = results.trueReferable;
rawDarkSafetyPct = sum(results.rawLowLightSafe(refIdx)) / nReferable * 100;
rvDarkSafetyPct  = sum(results.rvLowLightSafe(refIdx))  / nReferable * 100;

rawBlurSafetyPct = sum(results.rawBlurSafe(refIdx))     / nReferable * 100;
rvBlurSafetyPct  = sum(results.rvBlurSafe(refIdx))      / nReferable * 100;

% Uncertainty-Aware Selective Prediction Metrics
confIdx    = results.isConfident;
nConfident = sum(confIdx);
nUncertain = nTotal - nConfident;
confAcc    = sum(results.cnnOnlyCorrect(confIdx)) / max(1, nConfident) * 100;
uncertAcc  = sum(results.cnnOnlyCorrect(~confIdx)) / max(1, nUncertain) * 100;

fprintf('\n====================================================================\n');
fprintf('   RURALVISION AI - ABLATION & FIELD STRESS-TEST BENCHMARK (N=%d)\n', nTotal);
fprintf('====================================================================\n');
fprintf('1. CLEAN BASELINE REFERABLE ACCURACY:\n');
fprintf('   - CNN-Only Model:                        %.1f%%\n', cnnOnlyAcc);
fprintf('   - Integrated RuralVision AI Pipeline:    %.1f%% (+%d cases rescued, %d hurt)\n', ...
    integratedAcc, casesFixed, casesHurt);
fprintf('\n2. RURAL LOW-LIGHT STRESS TEST (45%% Brightness Drop | N_ref=%d):\n', nReferable);
fprintf('   - Unprotected Raw CNN Safety Rate:       %.1f%% (%.1f%% silent false negatives)\n', ...
    rawDarkSafetyPct, 100 - rawDarkSafetyPct);
fprintf('   - RuralVision AI (Gate + CLAHE) Safety:  %.1f%%\n', rvDarkSafetyPct);
fprintf('\n3. RURAL MOTION-BLUR STRESS TEST (Handheld Shake | N_ref=%d):\n', nReferable);
fprintf('   - Unprotected Raw CNN Safety Rate:       %.1f%% (%.1f%% silent false negatives)\n', ...
    rawBlurSafetyPct, 100 - rawBlurSafetyPct);
fprintf('   - RuralVision AI (Laplacian Blur Gate):  %.1f%%\n', rvBlurSafetyPct);
fprintf('\n4. UNCERTAINTY-AWARE SELECTIVE PREDICTION CHECK (Conf >= 55%% & Margin >= 12%%):\n');
fprintf('   - Auto-Cleared Confident Cases (%d / %d = %.1f%%):  %.1f%% Referable Accuracy\n', ...
    nConfident, nTotal, nConfident/nTotal*100, confAcc);
fprintf('   - Deferred Uncertain Cases (%d / %d = %.1f%%):      %.1f%% Raw Accuracy (Safely Routed to Specialist)\n', ...
    nUncertain, nTotal, nUncertain/nTotal*100, uncertAcc);
fprintf('====================================================================\n');

%% --- Save Data & Generate Expo Benchmark Figure ---
save(fullfile(resultsDir, 'ablation_stress_results.mat'), 'results');
writetable(results, fullfile(resultsDir, 'Rural_StressTest_Report.csv'));

benchFig = figure('Name','RuralVision AI - Field Stress-Test Benchmark', ...
    'Position',[100 100 1050 460], 'Color','w');

subplot(1,2,1);
b1 = bar(categorical({'CNN-Only','RuralVision AI'}), [cnnOnlyAcc, integratedAcc], 0.5);
b1.FaceColor = 'flat';
b1.CData(1,:) = [0.55 0.60 0.68];
b1.CData(2,:) = [0.10 0.55 0.30];
ylim([0 108]);
ylabel('Referable DR Accuracy (%)','FontWeight','bold');
title('A. Clean Clinic Ablation Study','FontSize',12,'FontWeight','bold');
grid on;
text(1:2, [cnnOnlyAcc, integratedAcc] + 2.5, ...
    {sprintf('%.1f%%',cnnOnlyAcc), sprintf('%.1f%%',integratedAcc)}, ...
    'HorizontalAlignment','center','FontWeight','bold','FontSize',11);

subplot(1,2,2);
condLabels = categorical({'Low-Light Capture','Motion-Blur Capture'});
condLabels = reordercats(condLabels, {'Low-Light Capture','Motion-Blur Capture'});
yVals = [rawDarkSafetyPct, rvDarkSafetyPct; rawBlurSafetyPct, rvBlurSafetyPct];
b2 = bar(condLabels, yVals);
b2(1).FaceColor = [0.82 0.25 0.25];
b2(2).FaceColor = [0.12 0.45 0.75];
ylim([0 112]);
ylabel('Sight-Threatening DR Safety Rate (%)','FontWeight','bold');
title('B. Rural Field Degradation Stress-Test','FontSize',12,'FontWeight','bold');
legend({'Unprotected Raw CNN','RuralVision AI (Quality Gate + CLAHE)'},'Location','southoutside');
grid on;

for k = 1:2
    text(k - 0.15, yVals(k,1) + 2.5, sprintf('%.1f%%',yVals(k,1)), ...
        'HorizontalAlignment','center','FontWeight','bold','FontSize',10);
    text(k + 0.15, yVals(k,2) + 2.5, sprintf('%.1f%%',yVals(k,2)), ...
        'HorizontalAlignment','center','FontWeight','bold','FontSize',10);
end

sgtitle(sprintf('RuralVision AI Clinical Safety & Robustness Benchmark (N = %d Retinal Scans)', nTotal), ...
    'FontSize',14,'FontWeight','bold');

chartFile = fullfile(resultsDir, 'Rural_StressTest_Benchmark.png');
exportgraphics(benchFig, chartFile, 'Resolution', 200);
fprintf('\nBenchmark chart saved to: %s\n', chartFile);

%% --- Helper Functions ---
function flag = detectMacularExudateFlag(I)
    gray = rgb2gray(im2double(I));
    [h, w] = size(gray);
    centerRegion = gray(round(h*0.40):round(h*0.60), round(w*0.40):round(w*0.60));

    brightThresh = graythresh(centerRegion) * 1.6;
    brightMask = centerRegion > brightThresh;
    brightMask = bwareaopen(brightMask, 40);

    stats = regionprops(brightMask, 'Area');
    if isempty(stats)
        flag = false;
        return;
    end
    maxBlobArea = max([stats.Area]);
    flag = maxBlobArea > 60;
end

function q = runFastQualityGate(I)
    Id = im2double(I);
    gray = rgb2gray(Id);
    brightness = mean(gray(:)) * 255;
    contrast   = std(gray(:)) * 255;
    lap = imfilter(gray, [0 1 0; 1 -4 1; 0 1 0], 'replicate');
    sharpness  = var(lap(:));

    q.good = (brightness >= 25) && (brightness <= 245) && ...
             (contrast >= 10) && (sharpness >= 0.0002);
end

function I_out = applyCLAHE(I)
    lab = rgb2lab(I);
    L = lab(:,:,1) / 100;
    L = adapthisteq(L, 'ClipLimit', 0.015, 'NumTiles', [8 8]);
    lab(:,:,1) = L * 100;
    I_out = lab2rgb(lab, 'OutputType', 'uint8');
end