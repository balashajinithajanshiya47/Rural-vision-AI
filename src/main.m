function main

clc;
close all;

%% ============================================================
%  RuralVision AI
%  Explainable AI-Based Diabetic Retinopathy Screening
%  MATLAB Prototype (Bilateral Safety Triage + Uncertainty Gate +
%  Operator Coaching + Tamil Report + Camp Dashboard + Referral Slip)
% =============================================================

projectRoot = fileparts(fileparts(mfilename('fullpath')));

modelPath = fullfile( ...
    projectRoot, ...
    'models', ...
    'RuralVision_DR_Model.mat');

resultsFolder = fullfile(projectRoot,'results');

if ~isfolder(resultsFolder)
    mkdir(resultsFolder);
end

%% Load trained model if available

trainedNet = [];
inputSize = [224 224 3];
modelLoaded = false;

if isfile(modelPath)

    try

        data = load(modelPath);

        trainedNet = data.trainedNet;

        if isfield(data,'inputSize')
            inputSize = data.inputSize;
        end

        modelLoaded = true;

    catch ME

        warning('Could not load model: %s',ME.message);

    end

end

%% Application data

appData.patientID = sprintf('RV-%s-%04d', datestr(now,'yyyy'), randi([1000 9999]));
appData.currentImage = [];
appData.currentEye = 'Left Eye';
appData.currentQuality = 'Not checked';
appData.prediction = 'Not analyzed';
appData.confidence = 0;
appData.scoreMargin = 0;
appData.gradcam = [];
appData.previousImage = [];
appData.doctorReview = 'Not reviewed';
appData.doctorName = '';
appData.doctorNotes = '';
appData.prescription = '';
appData.referralCenter = '';
appData.followUpDate = '';
appData.followUpNote = '';

% Bilateral & Systemic-Ocular Risk Engine State
appData.bilateral.LeftEye  = struct('quality','Not checked','prediction','Not analyzed','confidence',0,'margin',0,'image',[],'gradcam',[]);
appData.bilateral.RightEye = struct('quality','Not checked','prediction','Not analyzed','confidence',0,'margin',0,'image',[],'gradcam',[]);
appData.worseEyeResult     = 'Not analyzed';
appData.triagePriority     = 'Pending Screening';
appData.triageSummary      = 'Screen both eyes to compute bilateral systemic-ocular triage.';

% Offline Clinic Camp Queue Persistence (auto-migrates legacy schemas safely)
appData.campQueueFile = fullfile(resultsFolder,'Camp_Triage_Queue.mat');
emptyQueue = struct('Timestamp',{},'PatientID',{},'PatientName',{},'Age',{}, ...
    'HbA1c',{},'BP',{},'LeftEye',{},'RightEye',{},'WorseEye',{}, ...
    'TriageTier',{},'PriorityRank',{},'DoctorReview',{},'ReferralCenter',{});

if isfile(appData.campQueueFile)
    qData = load(appData.campQueueFile,'campQueue');
    if isfield(qData,'campQueue') && isequal(fieldnames(qData.campQueue), fieldnames(emptyQueue))
        appData.campQueue = qData.campQueue;
    else
        appData.campQueue = emptyQueue;
    end
else
    appData.campQueue = emptyQueue;
end

%% ============================================================
% MAIN WINDOW
% =============================================================

fig = uifigure( ...
    'Name','RuralVision AI - Diabetic Retinopathy Screening', ...
    'Position',[50 40 1450 900], ...
    'Scrollable','on', ...
    'Color',[0.96 0.97 0.98]);

%% Title

uilabel(fig, ...
    'Text','RuralVision AI', ...
    'Position',[30 850 500 35], ...
    'FontSize',26, ...
    'FontWeight','bold');

uilabel(fig, ...
    'Text','Explainable AI-Based Diabetic Retinopathy Screening & Rural Eye-Care Support', ...
    'Position',[30 820 900 25], ...
    'FontSize',14);

%% ============================================================
% PATIENT PROFILE
% =============================================================

patientPanel = uipanel(fig, ...
    'Title','1. Patient Profile', ...
    'Position',[20 500 400 300]);

uilabel(patientPanel, ...
    'Text','Patient Name', ...
    'Position',[20 240 130 22]);

nameField = uieditfield(patientPanel,'text', ...
    'Position',[155 240 210 25], ...
    'Placeholder','Enter name');

uilabel(patientPanel, ...
    'Text','Age', ...
    'Position',[20 205 130 22]);

ageField = uieditfield(patientPanel,'numeric', ...
    'Position',[155 205 210 25], ...
    'Value',40);

uilabel(patientPanel, ...
    'Text','Diabetes Duration', ...
    'Position',[20 170 130 22]);

diabetesField = uieditfield(patientPanel,'numeric', ...
    'Position',[155 170 210 25], ...
    'Value',5);

uilabel(patientPanel, ...
    'Text','HbA1c (%)', ...
    'Position',[20 135 130 22]);

hba1cField = uieditfield(patientPanel,'numeric', ...
    'Position',[155 135 210 25], ...
    'Value',7);

uilabel(patientPanel, ...
    'Text','Blood Glucose', ...
    'Position',[20 100 130 22]);

glucoseField = uieditfield(patientPanel,'numeric', ...
    'Position',[155 100 210 25], ...
    'Value',140);

uilabel(patientPanel, ...
    'Text','Systolic BP', ...
    'Position',[20 65 130 22]);

sysBPField = uieditfield(patientPanel,'numeric', ...
    'Position',[155 65 95 25], ...
    'Value',120);

uilabel(patientPanel, ...
    'Text','Diastolic BP', ...
    'Position',[260 65 90 22]);

diaBPField = uieditfield(patientPanel,'numeric', ...
    'Position',[330 65 40 25], ...
    'Value',80);

uilabel(patientPanel, ...
    'Text','Language', ...
    'Position',[20 30 100 22]);

languageDrop = uidropdown(patientPanel, ...
    'Items',{'English','Tanglish','Tamil (தமிழ்)'}, ...
    'Position',[155 30 210 25]);

%% ============================================================
% PREVIOUS SCREENING
% =============================================================

historyPanel = uipanel(fig, ...
    'Title','Previous Screening History', ...
    'Position',[20 250 400 230]);

uilabel(historyPanel, ...
    'Text','Previous Date', ...
    'Position',[20 170 130 22]);

previousDateField = uieditfield(historyPanel,'text', ...
    'Position',[155 170 210 25], ...
    'Value','Not available');

uilabel(historyPanel, ...
    'Text','Previous DR Status', ...
    'Position',[20 130 130 22]);

previousStatusDrop = uidropdown(historyPanel, ...
    'Items',{ ...
    'Not available', ...
    'No DR', ...
    'Mild NPDR', ...
    'Moderate NPDR', ...
    'Severe NPDR', ...
    'Proliferative DR'}, ...
    'Position',[155 130 210 25]);

uilabel(historyPanel, ...
    'Text','Previous Notes', ...
    'Position',[20 90 130 22]);

previousNotesField = uitextarea(historyPanel, ...
    'Position',[155 40 210 70]);

%% ============================================================
% FUNDUS IMAGE
% =============================================================

imagePanel = uipanel(fig, ...
    'Title','2. Fundus Image', ...
    'Position',[440 500 470 300]);

uilabel(imagePanel, ...
    'Text','Select Eye', ...
    'Position',[20 240 80 22]);

eyeDrop = uidropdown(imagePanel, ...
    'Items',{'Left Eye','Right Eye'}, ...
    'Position',[105 240 130 25], ...
    'ValueChangedFcn',@eyeChanged);

uploadButton = uibutton(imagePanel,'push', ...
    'Text','Upload Image', ...
    'Position',[250 240 100 28], ...
    'ButtonPushedFcn',@uploadImage);

cameraButton = uibutton(imagePanel,'push', ...
    'Text','Camera', ...
    'Position',[355 240 80 28], ...
    'ButtonPushedFcn',@captureCamera);

imageAxes = uiaxes(imagePanel, ...
    'Position',[20 20 415 205]);

imageAxes.XTick = [];
imageAxes.YTick = [];

%% ============================================================
% AI RESULT
% =============================================================

resultPanel = uipanel(fig, ...
    'Title','3. AI Screening Result', ...
    'Position',[930 500 490 300]);

uilabel(resultPanel, ...
    'Text','Model Status', ...
    'Position',[20 245 120 22]);

modelStatusLabel = uilabel(resultPanel, ...
    'Text',modelStatusText(), ...
    'Position',[145 245 325 22]);

uilabel(resultPanel, ...
    'Text','Image Quality', ...
    'Position',[20 205 120 22]);

qualityLabel = uilabel(resultPanel, ...
    'Text','Not checked', ...
    'Position',[145 205 325 28], ...
    'WordWrap','on', ...
    'FontWeight','bold');

uilabel(resultPanel, ...
    'Text','DR Result', ...
    'Position',[20 160 120 22]);

resultLabel = uilabel(resultPanel, ...
    'Text','Not analyzed', ...
    'Position',[145 155 325 32], ...
    'WordWrap','on', ...
    'FontSize',15, ...
    'FontWeight','bold');

uilabel(resultPanel, ...
    'Text','Confidence', ...
    'Position',[20 120 120 22]);

confidenceLabel = uilabel(resultPanel, ...
    'Text','0 %', ...
    'Position',[145 120 325 22], ...
    'FontWeight','bold');

analyzeButton = uibutton(resultPanel,'push', ...
    'Text','ANALYZE IMAGE', ...
    'Position',[20 65 200 40], ...
    'FontWeight','bold', ...
    'ButtonPushedFcn',@analyzeImage);

reportButton = uibutton(resultPanel,'push', ...
    'Text','Generate Report', ...
    'Position',[240 65 200 40], ...
    'ButtonPushedFcn',@generateReport);

%% ============================================================
% EXPLAINABILITY
% =============================================================

explainPanel = uipanel(fig, ...
    'Title','4. Explainable AI - Grad-CAM', ...
    'Position',[440 250 470 230]);

gradAxes = uiaxes(explainPanel, ...
    'Position',[20 22 415 178]);

gradAxes.XTick = [];
gradAxes.YTick = [];

uilabel(explainPanel, ...
    'Text','Model Attention (Blue = Low -> Red/Yellow = High). Highlights regions guiding AI output.', ...
    'Position',[20 4 430 18], ...
    'FontSize',9);

%% ============================================================
% REPORT
% =============================================================

reportPanel = uipanel(fig, ...
    'Title','5. Patient-Friendly Report', ...
    'Position',[930 250 490 230]);

reportArea = uitextarea(reportPanel, ...
    'Position',[15 15 460 190], ...
    'Editable','off');

%% ============================================================
% ACTION BUTTONS
% =============================================================

actionPanel = uipanel(fig, ...
    'Title','6. Clinical Support & Digital Health Passport', ...
    'Position',[20 20 1400 210]);

comparisonButton = uibutton(actionPanel,'push', ...
    'Text','Prev vs Curr', ...
    'Position',[15 135 115 35], ...
    'ButtonPushedFcn',@compareImages);

doctorButton = uibutton(actionPanel,'push', ...
    'Text','Doctor Review', ...
    'Position',[138 135 115 35], ...
    'ButtonPushedFcn',@doctorReview);

clinicalButton = uibutton(actionPanel,'push', ...
    'Text','What Test Next?', ...
    'Position',[261 135 120 35], ...
    'ButtonPushedFcn',@clinicalSupport);

treatmentButton = uibutton(actionPanel,'push', ...
    'Text','Treatment/Meds', ...
    'Position',[389 135 120 35], ...
    'ButtonPushedFcn',@treatmentInfo);

whatIfButton = uibutton(actionPanel,'push', ...
    'Text','What-If Sim', ...
    'Position',[517 135 95 35], ...
    'ButtonPushedFcn',@whatIfSimulation);

timelineButton = uibutton(actionPanel,'push', ...
    'Text','Timeline', ...
    'Position',[620 135 80 35], ...
    'ButtonPushedFcn',@showTimeline);

passportButton = uibutton(actionPanel,'push', ...
    'Text','Save Passport', ...
    'Position',[708 135 115 35], ...
    'FontWeight','bold', ...
    'ButtonPushedFcn',@savePassport);

referralSlipButton = uibutton(actionPanel,'push', ...
    'Text','Referral Slip', ...
    'Position',[831 135 115 35], ...
    'FontWeight','bold', ...
    'BackgroundColor',[0.45 0.22 0.65], ...
    'FontColor',[1 1 1], ...
    'ButtonPushedFcn',@exportReferralSlip);

queueAddButton = uibutton(actionPanel,'push', ...
    'Text','+ Camp Queue', ...
    'Position',[954 135 125 35], ...
    'FontWeight','bold', ...
    'BackgroundColor',[0.12 0.45 0.75], ...
    'FontColor',[1 1 1], ...
    'ButtonPushedFcn',@addToCampQueue);

campDashButton = uibutton(actionPanel,'push', ...
    'Text',sprintf('Dashboard (%d)',numel(appData.campQueue)), ...
    'Position',[1087 135 135 35], ...
    'FontWeight','bold', ...
    'BackgroundColor',[0.10 0.55 0.30], ...
    'FontColor',[1 1 1], ...
    'ButtonPushedFcn',@openCampDashboard);

resetPatientButton = uibutton(actionPanel,'push', ...
    'Text','Next Patient', ...
    'Position',[1230 135 155 35], ...
    'ButtonPushedFcn',@resetForNextPatient);

%% Follow-up fields

uilabel(actionPanel, ...
    'Text','Follow-up Date', ...
    'Position',[20 85 100 22]);

followUpDateField = uieditfield(actionPanel,'text', ...
    'Position',[125 85 150 25], ...
    'Placeholder','YYYY-MM-DD');

uilabel(actionPanel, ...
    'Text','Follow-up Note', ...
    'Position',[300 85 100 22]);

followUpNoteField = uieditfield(actionPanel,'text', ...
    'Position',[405 85 300 25], ...
    'Placeholder','Enter follow-up reminder');

uilabel(actionPanel, ...
    'Text','Referral Center', ...
    'Position',[730 85 110 22]);

referralField = uieditfield(actionPanel,'text', ...
    'Position',[845 85 300 25], ...
    'Placeholder','Doctor-entered verified center');

statusLabel = uilabel(actionPanel, ...
    'Text','Ready', ...
    'Position',[20 20 1350 40], ...
    'WordWrap','on', ...
    'FontWeight','bold');

%% ============================================================
% CALLBACKS
% =============================================================

    function eyeChanged(src,~)

        appData.currentEye = src.Value;
        eyeKey = strrep(src.Value,' ','');
        eyeRecord = appData.bilateral.(eyeKey);

        appData.currentImage   = eyeRecord.image;
        appData.currentQuality = eyeRecord.quality;
        appData.prediction     = eyeRecord.prediction;
        appData.confidence     = eyeRecord.confidence;
        appData.scoreMargin    = eyeRecord.margin;
        appData.gradcam        = eyeRecord.gradcam;

        qualityLabel.Text = eyeRecord.quality;
        resultLabel.Text  = eyeRecord.prediction;
        if contains(eyeRecord.prediction,'UNCERTAIN','IgnoreCase',true)
            resultLabel.FontColor = [0.80 0.35 0.00];
        else
            resultLabel.FontColor = [0 0 0];
        end
        if eyeRecord.confidence > 0
            confidenceLabel.Text = sprintf('%.2f %% (Margin: %.1f%%)',eyeRecord.confidence,eyeRecord.margin);
        else
            confidenceLabel.Text = '0 %';
        end

        if ~isempty(eyeRecord.image)
            imshow(eyeRecord.image,'Parent',imageAxes);
            title(imageAxes, src.Value, 'FontSize', 11);
            if ~isempty(eyeRecord.gradcam)
                showGradCAM(imresize(eyeRecord.image,inputSize(1:2)),eyeRecord.gradcam);
            else
                cla(gradAxes);
            end
        else
            cla(imageAxes);
            title(imageAxes, ['Upload ' src.Value], 'FontSize', 11);
            cla(gradAxes);
        end

        statusLabel.FontColor = [0 0 0];
        statusLabel.Text = ...
            ['Selected eye: ' src.Value ' (Saved status: ' eyeRecord.prediction ')'];

    end

%% Upload image

    function uploadImage(~,~)

        [file,path] = uigetfile( ...
            {'*.jpg;*.jpeg;*.png;*.bmp','Image Files'});

        if isequal(file,0)
            return;
        end

        imagePath = fullfile(path,file);

        try

            I = imread(imagePath);

            if size(I,3) == 1
                I = repmat(I,[1 1 3]);
            end

            appData.currentImage = I;

            imshow(I,'Parent',imageAxes);

            title(imageAxes, appData.currentEye, 'FontSize', 11);

            quality = checkImageQuality(I);

            appData.currentQuality = quality.text;

            qualityLabel.Text = quality.text;

            if quality.good
                qualityLabel.FontColor = [0.05 0.50 0.15];
                statusLabel.FontColor  = [0 0 0];
                statusLabel.Text = ...
                    [appData.currentEye ' image loaded. Quality check passed.'];
            else
                qualityLabel.FontColor = [0.75 0.10 0.10];
                statusLabel.FontColor  = [0.75 0.10 0.10];
                statusLabel.Text = ...
                    ['CAPTURE GUIDANCE: ' quality.text];
            end

        catch ME

            uialert(fig,ME.message,'Image Error');

        end

    end

%% Camera

    function captureCamera(~,~)

        try

            cameras = webcamlist;

            if isempty(cameras)
                uialert(fig, ...
                    'No webcam detected.', ...
                    'Camera');
                return;
            end

            cam = webcam(1);

            previewFigure = figure( ...
                'Name','RuralVision AI Camera');

            preview(cam);

            uiwait(msgbox( ...
                'Camera preview opened. Close this message after positioning the eye.', ...
                'Camera'));

            I = snapshot(cam);

            clear cam;

            close(previewFigure);

            appData.currentImage = I;

            imshow(I,'Parent',imageAxes);

            title(imageAxes, appData.currentEye, 'FontSize', 11);

            quality = checkImageQuality(I);

            appData.currentQuality = quality.text;

            qualityLabel.Text = quality.text;

            if quality.good
                qualityLabel.FontColor = [0.05 0.50 0.15];
            else
                qualityLabel.FontColor = [0.75 0.10 0.10];
            end

        catch ME

            uialert(fig, ...
                ['Camera error: ' ME.message], ...
                'Camera');

        end

    end

%% Analyze image

    function analyzeImage(~,~)

        if isempty(appData.currentImage)

            uialert(fig, ...
                'Please upload or capture a fundus image first.', ...
                'No Image');

            return;
        end

        quality = checkImageQuality(appData.currentImage);

        appData.currentQuality = quality.text;

        qualityLabel.Text = quality.text;

        if ~quality.good

            qualityLabel.FontColor = [0.75 0.10 0.10];
            resultLabel.FontColor  = [0.75 0.10 0.10];
            resultLabel.Text       = 'Recapture Required';

            confidenceLabel.Text = 'Blocked by Quality Gate';

            statusLabel.FontColor = [0.75 0.10 0.10];
            statusLabel.Text = ...
                ['OPERATOR COACHING: ' quality.text];

            return;

        end

        qualityLabel.FontColor = [0.05 0.50 0.15];

        if ~modelLoaded

            resultLabel.Text = 'Model Not Available';

            confidenceLabel.Text = 'Not available';

            statusLabel.Text = ...
                'Train the model first using train_dr_model.m';

            return;

        end

        try

            statusLabel.FontColor = [0 0 0];
            statusLabel.Text = ['Running AI screening for ' appData.currentEye '...'];

            drawnow;

            I = appData.currentImage;

            inputImage = imresize(I,inputSize(1:2));

            if size(inputImage,3) == 1
                inputImage = repmat(inputImage,[1 1 3]);
            end

            [predictedLabel,scores] = classify( ...
                trainedNet,inputImage);

            sortedScores = sort(scores,'descend');
            confidence   = sortedScores(1)*100;
            scoreMargin  = (sortedScores(1) - sortedScores(2))*100;

            rawResult = convertPrediction(char(predictedLabel));

            % Uncertainty-Aware Clinical Safety Gate
            if confidence < 55 || scoreMargin < 12
                resultText = sprintf('UNCERTAIN (%s?) - Refer Specialist', rawResult);
                resultLabel.FontColor = [0.80 0.35 0.00];
            else
                resultText = rawResult;
                resultLabel.FontColor = [0 0 0];
            end

            appData.prediction  = resultText;
            appData.confidence  = confidence;
            appData.scoreMargin = scoreMargin;

            resultLabel.Text = resultText;

            confidenceLabel.Text = ...
                sprintf('%.2f %% (Margin: %.1f%%)',confidence,scoreMargin);

            %% Grad-CAM

            try

                camMap = gradCAM( ...
                    trainedNet, ...
                    inputImage, ...
                    predictedLabel);

                appData.gradcam = camMap;

                showGradCAM(inputImage,camMap);

            catch

                appData.gradcam = [];

                cla(gradAxes);

                text(gradAxes,0.1,0.5, ...
                    'Grad-CAM not available for this model.', ...
                    'FontSize',12);

            end

            % Store eye-specific findings in bilateral record
            eyeKey = strrep(appData.currentEye,' ','');
            appData.bilateral.(eyeKey).image      = appData.currentImage;
            appData.bilateral.(eyeKey).quality    = appData.currentQuality;
            appData.bilateral.(eyeKey).prediction = appData.prediction;
            appData.bilateral.(eyeKey).confidence = appData.confidence;
            appData.bilateral.(eyeKey).margin     = appData.scoreMargin;
            appData.bilateral.(eyeKey).gradcam    = appData.gradcam;

            % Compute Bilateral + Systemic-Ocular Clinical Triage
            evaluateClinicalTriage();

            generateReport();

        catch ME

            uialert(fig, ...
                ['Prediction error: ' ME.message], ...
                'AI Error');

        end

    end

%% Generate report

    function generateReport(~,~)

        patientName = strtrim(nameField.Value);

        if isempty(patientName)
            patientName = 'Patient';
        end

        age = ageField.Value;
        diabetesDuration = diabetesField.Value;
        hba1c = hba1cField.Value;
        glucose = glucoseField.Value;
        systolic = sysBPField.Value;
        diastolic = diaBPField.Value;

        previousDate = previousDateField.Value;
        previousStatus = previousStatusDrop.Value;

        currentDate = datestr(datetime('now'),'yyyy-mm-dd');

        if strcmp(languageDrop.Value,'Tamil (தமிழ்)')

            if startsWith(appData.triagePriority,'RED')
                trafficBanner = '🔴 சிவப்பு எச்சரிக்கை (RED): உடனடி கண் மருத்துவர் பரிசோதனை அவசியம் (< 2 வாரங்கள்)';
            elseif contains(appData.triagePriority,'INCOMPLETE')
                trafficBanner = '🟡 மஞ்சள் எச்சரிக்கை (AMBER): இரு கண்களையும் பரிசோதித்த பிறகே இறுதி முடிவு எடுக்கப்படும்';
            elseif startsWith(appData.triagePriority,'AMBER')
                trafficBanner = '🟡 மஞ்சள் எச்சரிக்கை (AMBER): விரைவில் கண் மருத்துவரை அணுகவும்';
            else
                trafficBanner = '🟢 பச்சை நிலை (GREEN): தற்போதைக்கு பாதிப்பு இல்லை — 12 மாதங்களுக்கு ஒருமுறை பரிசோதனை போதும்';
            end

            reportText = sprintf([ ...
                'RURALVISION AI - கண் விழித்திரை பரிசோதனை அறிக்கை\n\n' ...
                '%s\n\n' ...
                'நோயாளி ID: %s | பெயர்: %s | வயது: %.0f\n' ...
                'சர்க்கரை நோய் காலம்: %.1f ஆண்டுகள் | HbA1c: %.1f %%\n' ...
                'இரத்த சர்க்கரை: %.1f mg/dL | இரத்த அழுத்தம் (BP): %.0f / %.0f mmHg\n\n' ...
                'பரிசோதிக்கப்பட்ட கண்: %s (%s)\n' ...
                'படத்தின் தரம்: %s\n' ...
                'AI பரிசோதனை முடிவு: %s (நம்பகத்தன்மை: %.2f %%)\n\n' ...
                '--- இரு கண்கள் & ஆபத்து மதிப்பீடு ---\n' ...
                'இடது கண்: %s | வலது கண்: %s\n' ...
                'முன்னுரிமை நிலை: %s\n' ...
                'அடுத்த பரிசோதனை தேதி: %s\n' ...
                'முந்தைய பரிசோதனை (%s): %s\n' ...
                'மருத்துவர் ஆய்வு: %s\n\n' ...
                'முக்கிய குறிப்பு:\n' ...
                '• இது AI ஆரம்பகட்ட பரிசோதனை முடிவு மட்டுமே; கண் மருத்துவரின் இறுதி ஆலோசனை அவசியம்.\n' ...
                '• சர்க்கரை அளவு (HbA1c < 7%%) மற்றும் இரத்த அழுத்தத்தை கட்டுக்குள் வைக்கவும்.\n'], ...
                trafficBanner, ...
                appData.patientID, patientName, age, ...
                diabetesDuration, hba1c, ...
                glucose, systolic, diastolic, ...
                appData.currentEye, currentDate, ...
                appData.currentQuality, ...
                appData.prediction, appData.confidence, ...
                appData.bilateral.LeftEye.prediction, ...
                appData.bilateral.RightEye.prediction, ...
                appData.triagePriority, ...
                followUpDateField.Value, ...
                previousDate, previousStatus, ...
                appData.doctorReview);

        elseif strcmp(languageDrop.Value,'Tanglish')

            reportText = sprintf([ ...
                'RURALVISION AI - SCREENING REPORT\n\n' ...
                'Patient ID: %s | Name: %s | Age: %.0f\n' ...
                'Diabetes duration: %.1f years | HbA1c: %.1f %%\n' ...
                'Blood glucose: %.1f | Blood pressure: %.0f / %.0f mmHg\n\n' ...
                'Active Eye: %s (%s)\n' ...
                'Image quality: %s\n' ...
                'Active Eye AI result: %s (Confidence: %.2f %%)\n\n' ...
                '--- BILATERAL & SYSTEMIC TRIAGE ---\n' ...
                'Left Eye: %s | Right Eye: %s\n' ...
                'Worse Eye: %s\n' ...
                'Triage Urgency: %s\n' ...
                'Follow-up Date: %s\n' ...
                'Clinical Risk Note: %s\n\n' ...
                'Previous screening (%s): %s\n' ...
                'Doctor review: %s\n\n' ...
                'IMPORTANT:\n' ...
                'Idhu AI screening/support result mattum. ' ...
                'Final diagnosis doctor/ophthalmologist confirm panna vendum.\n'], ...
                appData.patientID, patientName, age, ...
                diabetesDuration, hba1c, ...
                glucose, systolic, diastolic, ...
                appData.currentEye, currentDate, ...
                appData.currentQuality, ...
                appData.prediction, appData.confidence, ...
                appData.bilateral.LeftEye.prediction, ...
                appData.bilateral.RightEye.prediction, ...
                appData.worseEyeResult, ...
                appData.triagePriority, ...
                followUpDateField.Value, ...
                appData.triageSummary, ...
                previousDate, previousStatus, ...
                appData.doctorReview);

        else

            reportText = sprintf([ ...
                'RURALVISION AI - SCREENING REPORT\n\n' ...
                'Patient ID: %s | Name: %s | Age: %.0f\n' ...
                'Diabetes duration: %.1f years | HbA1c: %.1f %%\n' ...
                'Blood glucose: %.1f | Blood pressure: %.0f / %.0f mmHg\n\n' ...
                'Active Eye: %s (%s)\n' ...
                'Image quality: %s\n' ...
                'Active Eye AI result: %s (Confidence: %.2f %%)\n\n' ...
                '--- BILATERAL & SYSTEMIC TRIAGE ---\n' ...
                'Left Eye: %s | Right Eye: %s\n' ...
                'Worse Eye: %s\n' ...
                'Triage Urgency: %s\n' ...
                'Recommended Follow-Up Date: %s\n' ...
                'Clinical Risk Note: %s\n\n' ...
                'Previous screening (%s): %s\n' ...
                'Doctor review: %s\n\n' ...
                'IMPORTANT:\n' ...
                'This is an AI screening/support result only. ' ...
                'Final diagnosis must be confirmed by a qualified clinician.\n'], ...
                appData.patientID, patientName, age, ...
                diabetesDuration, hba1c, ...
                glucose, systolic, diastolic, ...
                appData.currentEye, currentDate, ...
                appData.currentQuality, ...
                appData.prediction, appData.confidence, ...
                appData.bilateral.LeftEye.prediction, ...
                appData.bilateral.RightEye.prediction, ...
                appData.worseEyeResult, ...
                appData.triagePriority, ...
                followUpDateField.Value, ...
                appData.triageSummary, ...
                previousDate, previousStatus, ...
                appData.doctorReview);

        end

        reportArea.Value = splitlines(string(reportText));

    end

%% Compare previous and current images

    function compareImages(~,~)

        if isempty(appData.currentImage)

            uialert(fig, ...
                'Current image is not available.', ...
                'Comparison');

            return;

        end

        [file,path] = uigetfile( ...
            {'*.jpg;*.jpeg;*.png;*.bmp','Image Files'}, ...
            'Select Previous Eye Image');

        if isequal(file,0)
            return;
        end

        previousPath = fullfile(path,file);

        appData.previousImage = imread(previousPath);

        comparisonFig = figure( ...
            'Name','Previous vs Current Eye Image');

        subplot(1,2,1);

        imshow(appData.previousImage);

        title(['Previous - ' appData.currentEye]);

        subplot(1,2,2);

        imshow(appData.currentImage);

        title(['Current - ' appData.currentEye]);

        sgtitle('RuralVision AI - Image Comparison');

    end

%% Doctor review

    function doctorReview(~,~)

        answer = questdlg( ...
            'Select doctor review status:', ...
            'Doctor Review', ...
            'Confirmed','Not Confirmed','Needs Further Exam', ...
            'Confirmed');

        if isempty(answer)
            return;
        end

        appData.doctorReview = answer;

        doctorName = inputdlg( ...
            'Doctor name / reviewer:', ...
            'Doctor Review', ...
            1, ...
            {'Dr. K. Subramanian (Hub Ophthalmologist)'});

        if ~isempty(doctorName)
            appData.doctorName = doctorName{1};
        end

        notes = inputdlg( ...
            'Doctor notes:', ...
            'Doctor Review', ...
            5, ...
            {'Reviewed fundus & Grad-CAM overlay; approved clinical triage plan.'});

        if ~isempty(notes)
            appData.doctorNotes = notes{1};
        end

        if isempty(strtrim(referralField.Value))
            referralField.Value = 'District Hub Eye Hospital - Retina Specialty Clinic';
        end

        statusLabel.Text = ...
            ['Doctor review: ' appData.doctorReview ' by ' appData.doctorName ' | ' appData.triagePriority];

        generateReport();

    end

%% Clinical support

    function clinicalSupport(~,~)

        textMessage = sprintf([ ...
            'CLINICAL SUPPORT - WHAT TEST MAY BE CONSIDERED?\n\n' ...
            'This module does not automatically prescribe a test.\n\n' ...
            'Possible clinician-selected assessments can include:\n\n' ...
            '1. Visual acuity assessment\n' ...
            '2. Dilated eye examination\n' ...
            '3. Retinal/fundus photography\n' ...
            '4. OCT when clinically indicated\n' ...
            '5. Fluorescein angiography when clinically indicated\n\n' ...
            'The ophthalmologist should select the appropriate examination ' ...
            'based on the patient and clinical findings.']);

        uialert(fig, ...
            textMessage, ...
            'Clinical Support');

    end

%% Treatment / medicine education

    function treatmentInfo(~,~)

        textMessage = sprintf([ ...
            'TREATMENT / MEDICINE EDUCATION\n\n' ...
            'RuralVision AI does NOT autonomously prescribe medicines.\n\n' ...
            'Treatment decisions belong to the treating clinician.\n\n' ...
            'Depending on the clinical situation, doctors may consider ' ...
            'options such as observation/monitoring, retinal laser, ' ...
            'intravitreal treatment, or surgery in selected cases.\n\n' ...
            'Diabetes and cardiovascular risk-factor management are also ' ...
            'important parts of diabetic eye-care.\n\n' ...
            'Doctor-entered prescription/reminder can be stored in the ' ...
            'Digital Eye Health Passport.']);

        uialert(fig, ...
            textMessage, ...
            'Treatment Education');

        answer = questdlg( ...
            'Do you want to store a doctor-entered prescription/reminder?', ...
            'Doctor Entry', ...
            'Yes','No','No');

        if strcmp(answer,'Yes')

            prescription = inputdlg( ...
                'Enter doctor-provided medicine/prescription/reminder:', ...
                'Doctor Entry', ...
                5, ...
                {''});

            if ~isempty(prescription)

                appData.prescription = prescription{1};

            end

        end

    end

%% What-if simulation

    function whatIfSimulation(~,~)

        values = inputdlg( ...
            {'Hypothetical HbA1c (%)', ...
             'Hypothetical Systolic BP', ...
             'Hypothetical Diabetes Duration (years)'}, ...
            'RuralVision AI - What-If Simulation', ...
            1, ...
            {num2str(hba1cField.Value), ...
             num2str(sysBPField.Value), ...
             num2str(diabetesField.Value)});

        if isempty(values)
            return;
        end

        hba1c = str2double(values{1});
        bp = str2double(values{2});
        duration = str2double(values{3});

        message = sprintf([ ...
            'WHAT-IF SIMULATION\n\n' ...
            'HbA1c: %.1f %%\n' ...
            'Systolic BP: %.0f mmHg\n' ...
            'Diabetes duration: %.1f years\n\n' ...
            'These are hypothetical patient parameters.\n' ...
            'The simulation does NOT calculate a medical risk probability ' ...
            'or change the AI image prediction.\n\n' ...
            'Use these values for educational comparison and clinician discussion.'], ...
            hba1c,bp,duration);

        uialert(fig,message,'What-If Simulation');

    end

%% Timeline

    function showTimeline(~,~)

        currentDate = datestr(datetime('now'),'yyyy-mm-dd');

        timelineText = sprintf([ ...
            'RURALVISION AI - EYE HEALTH TIMELINE\n\n' ...
            'Patient ID: %s\n\n' ...
            'Previous screening\n' ...
            'Date: %s\n' ...
            'Status: %s\n\n' ...
            'Current bilateral screening\n' ...
            'Date: %s\n' ...
            'Left Eye: %s\n' ...
            'Right Eye: %s\n' ...
            'Worse Eye: %s\n' ...
            'Triage Priority: %s\n' ...
            'Next Follow-Up: %s\n\n' ...
            'Doctor review: %s (%s)\n'], ...
            appData.patientID, ...
            previousDateField.Value, ...
            previousStatusDrop.Value, ...
            currentDate, ...
            appData.bilateral.LeftEye.prediction, ...
            appData.bilateral.RightEye.prediction, ...
            appData.worseEyeResult, ...
            appData.triagePriority, ...
            followUpDateField.Value, ...
            appData.doctorReview, ...
            appData.doctorName);

        uialert(fig,timelineText,'Eye Health Timeline');

    end

%% Save digital eye-health passport

    function savePassport(~,~)

        patientName = strtrim(nameField.Value);

        if isempty(patientName)
            patientName = 'Patient';
        end

        timestamp = datestr(now,'yyyymmdd_HHMMSS');

        safeName = regexprep(patientName,'[^a-zA-Z0-9_]','_');

        reportFile = fullfile( ...
            resultsFolder, ...
            ['EyeHealthPassport_' safeName '_' timestamp '.txt']);

        passportFile = fullfile( ...
            resultsFolder, ...
            ['EyeHealthPassport_' safeName '_' timestamp '.mat']);

        currentDate = datestr(datetime('now'),'yyyy-mm-dd');

        passport.patientID = appData.patientID;
        passport.patientName = patientName;
        passport.age = ageField.Value;
        passport.diabetesDuration = diabetesField.Value;
        passport.hba1c = hba1cField.Value;
        passport.bloodGlucose = glucoseField.Value;
        passport.systolicBP = sysBPField.Value;
        passport.diastolicBP = diaBPField.Value;

        passport.eye = appData.currentEye;
        passport.date = currentDate;

        passport.imageQuality = appData.currentQuality;
        passport.aiPrediction = appData.prediction;
        passport.aiConfidence = appData.confidence;

        passport.leftEyeResult  = appData.bilateral.LeftEye.prediction;
        passport.rightEyeResult = appData.bilateral.RightEye.prediction;
        passport.worseEyeResult = appData.worseEyeResult;
        passport.triagePriority = appData.triagePriority;
        passport.triageSummary  = appData.triageSummary;

        passport.previousDate = previousDateField.Value;
        passport.previousStatus = previousStatusDrop.Value;
        passport.previousNotes = previousNotesField.Value;

        passport.doctorReview = appData.doctorReview;
        passport.doctorName = appData.doctorName;
        passport.doctorNotes = appData.doctorNotes;

        passport.prescription = appData.prescription;

        passport.followUpDate = followUpDateField.Value;
        passport.followUpNote = followUpNoteField.Value;

        passport.referralCenter = referralField.Value;

        save(passportFile,'passport');

        reportText = sprintf([ ...
            'RURALVISION AI - DIGITAL EYE HEALTH PASSPORT\n\n' ...
            'Patient ID: %s\n' ...
            'Patient: %s\n' ...
            'Age: %.0f\n' ...
            'Diabetes duration: %.1f years\n' ...
            'HbA1c: %.1f %%\n' ...
            'Blood glucose: %.1f\n' ...
            'Blood pressure: %.0f / %.0f mmHg\n\n' ...
            'Active Eye: %s\n' ...
            'Date: %s\n' ...
            'Image Quality: %s\n' ...
            'Active Eye AI Result: %s\n' ...
            'AI Confidence: %.2f %%\n\n' ...
            '--- BILATERAL & SYSTEMIC TRIAGE ---\n' ...
            'Left Eye Result: %s | Right Eye Result: %s\n' ...
            'Worse Eye: %s\n' ...
            'Triage Priority: %s\n' ...
            'Systemic-Ocular Assessment: %s\n\n' ...
            'Previous Screening Date: %s\n' ...
            'Previous DR Status: %s\n\n' ...
            'Doctor Review: %s\n' ...
            'Doctor: %s\n' ...
            'Doctor Notes: %s\n\n' ...
            'Doctor-entered Prescription/Reminder: %s\n\n' ...
            'Follow-up Date: %s\n' ...
            'Follow-up Note: %s\n\n' ...
            'Referral Center: %s\n'], ...
            appData.patientID, ...
            patientName, ...
            ageField.Value, ...
            diabetesField.Value, ...
            hba1cField.Value, ...
            glucoseField.Value, ...
            sysBPField.Value, ...
            diaBPField.Value, ...
            appData.currentEye, ...
            currentDate, ...
            appData.currentQuality, ...
            appData.prediction, ...
            appData.confidence, ...
            appData.bilateral.LeftEye.prediction, ...
            appData.bilateral.RightEye.prediction, ...
            appData.worseEyeResult, ...
            appData.triagePriority, ...
            appData.triageSummary, ...
            previousDateField.Value, ...
            previousStatusDrop.Value, ...
            appData.doctorReview, ...
            appData.doctorName, ...
            appData.doctorNotes, ...
            appData.prescription, ...
            followUpDateField.Value, ...
            followUpNoteField.Value, ...
            referralField.Value);

        fid = fopen(reportFile,'w','n','UTF-8');

        if fid ~= -1

            fprintf(fid,'%s',reportText);

            fclose(fid);

        end

        % Save bilateral images if available
        if ~isempty(appData.bilateral.LeftEye.image)
            imwrite(appData.bilateral.LeftEye.image, ...
                fullfile(resultsFolder,['LeftEye_' safeName '_' timestamp '.png']));
        end

        if ~isempty(appData.bilateral.RightEye.image)
            imwrite(appData.bilateral.RightEye.image, ...
                fullfile(resultsFolder,['RightEye_' safeName '_' timestamp '.png']));
        end

        % Save clean Grad-CAM overlay
        if ~isempty(appData.gradcam)

            camFile = fullfile( ...
                resultsFolder, ...
                ['GradCAM_' safeName '_' timestamp '.png']);

            try

                exportgraphics(gradAxes,camFile);

            catch

            end

        end

        % Auto-log patient into Offline Camp Triage Queue
        logCurrentPatientToQueue(false);

        uialert(fig, ...
            ['Bilateral Passport saved & logged to Camp Queue in:' newline resultsFolder], ...
            'Saved');

    end

%% One-Click Printable Clinical Referral Slip (HTML + Preview)

    function exportReferralSlip(~,~)

        if strcmp(appData.worseEyeResult,'Not analyzed')
            uialert(fig,'Please analyze at least one eye before generating a clinical referral slip.','Screening Incomplete');
            return;
        end

        pName = strtrim(nameField.Value);
        if isempty(pName)
            pName = 'Patient';
        end

        timestamp = datestr(now,'yyyymmdd_HHMMSS');
        safeName  = regexprep(pName,'[^a-zA-Z0-9_]','_');
        currentDate = datestr(datetime('now'),'yyyy-mm-dd');

        % Build visual panels: Original Left, Original Right, and Large Clean Grad-CAM Overlay
        leftImgTag  = '<div class="img-box">Left Eye Not Screened</div>';
        rightImgTag = '<div class="img-box">Right Eye Not Screened</div>';
        camImgTag   = '<div class="img-box">Grad-CAM Not Generated</div>';

        if ~isempty(appData.bilateral.LeftEye.image)
            lFile = ['Slip_Left_' safeName '_' timestamp '.png'];
            imwrite(appData.bilateral.LeftEye.image, fullfile(resultsFolder, lFile));
            leftImgTag = sprintf('<img src="%s" alt="Left Eye">', lFile);
        end

        if ~isempty(appData.bilateral.RightEye.image)
            rFile = ['Slip_Right_' safeName '_' timestamp '.png'];
            imwrite(appData.bilateral.RightEye.image, fullfile(resultsFolder, rFile));
            rightImgTag = sprintf('<img src="%s" alt="Right Eye">', rFile);
        end

        if ~isempty(appData.gradcam) && ~isempty(appData.currentImage)
            cFile = ['Slip_GradCAM_' safeName '_' timestamp '.png'];
            baseImg = im2double(imresize(appData.currentImage, inputSize(1:2)));
            camNorm = mat2gray(imresize(appData.gradcam, inputSize(1:2)));
            cmapRGB = ind2rgb(round(camNorm*255)+1, jet(256));
            blendedCam = uint8((0.58 * baseImg + 0.42 * cmapRGB) * 255);
            imwrite(blendedCam, fullfile(resultsFolder, cFile));
            camImgTag = sprintf('<img src="%s" alt="Grad-CAM Attention">', cFile);
        end

        % Per-eye quality & confidence lines
        leftMeta = sprintf('Quality: %s<br>Confidence: %.1f%% (Margin: %.1f%%)', ...
            appData.bilateral.LeftEye.quality, appData.bilateral.LeftEye.confidence, appData.bilateral.LeftEye.margin);
        if strcmp(appData.bilateral.LeftEye.prediction,'Not analyzed')
            leftMeta = 'Awaiting capture';
        end

        rightMeta = sprintf('Quality: %s<br>Confidence: %.1f%% (Margin: %.1f%%)', ...
            appData.bilateral.RightEye.quality, appData.bilateral.RightEye.confidence, appData.bilateral.RightEye.margin);
        if strcmp(appData.bilateral.RightEye.prediction,'Not analyzed')
            rightMeta = 'Awaiting capture';
        end

        % Explicit Uncertainty Callout if either eye was uncertain
        hasUncertainty = contains(appData.bilateral.LeftEye.prediction,'UNCERTAIN','IgnoreCase',true) || ...
                         contains(appData.bilateral.RightEye.prediction,'UNCERTAIN','IgnoreCase',true);
        if hasUncertainty
            uncertaintyHtml = ['<div style="background:#fef3c7;border-left:4px solid #d97706;padding:10px 14px;margin-bottom:14px;font-size:13px;color:#92400e;">' ...
                '<strong>AI Uncertainty Notice:</strong> Model confidence or inter-class margin fell below the automated clearance threshold (&lt;55% confidence or &lt;12% margin). Manual ophthalmologist grading is mandatory.</div>'];
        else
            uncertaintyHtml = '';
        end

        % Triage Banner Color
        if startsWith(appData.triagePriority,'RED')
            bannerBg = '#b91c1c';
        elseif startsWith(appData.triagePriority,'AMBER')
            bannerBg = '#d97706';
        else
            bannerBg = '#15803d';
        end

        refCenter = strtrim(referralField.Value);
        if isempty(refCenter)
            refCenter = 'District Hub Eye Hospital - Retina Specialty Clinic';
        end

        fDate = strtrim(followUpDateField.Value);
        if isempty(fDate)
            fDate = datestr(datetime('now') + days(365), 'yyyy-mm-dd');
        end

        fNote = strtrim(followUpNoteField.Value);
        if isempty(fNote)
            fNote = appData.triageSummary;
        end

        prevInfo = previousStatusDrop.Value;
        if ~strcmp(previousDateField.Value,'Not available') && ~isempty(strtrim(previousDateField.Value))
            prevInfo = sprintf('%s (%s)', previousStatusDrop.Value, previousDateField.Value);
        end

        docVerifyText = appData.doctorReview;
        if ~isempty(strtrim(appData.doctorName))
            docVerifyText = sprintf('%s — %s', appData.doctorReview, appData.doctorName);
        end
        if ~isempty(strtrim(appData.doctorNotes))
            docVerifyText = sprintf('%s<br><em>Note: %s</em>', docVerifyText, appData.doctorNotes);
        end

        % Clean SVG QR-style Patient Record Matrix Badge keyed to Patient ID
        qrSvg = buildRecordBadgeSVG(appData.patientID);

        slipFile = fullfile(resultsFolder, ['Clinical_Referral_Slip_' safeName '_' timestamp '.html']);

        htmlContent = sprintf([ ...
            '<!DOCTYPE html><html><head><meta charset="UTF-8">' ...
            '<title>RuralVision AI - Clinical Referral Slip</title>' ...
            '<style>' ...
            'body{font-family:Arial,sans-serif;margin:24px;color:#1e293b;background:#f8fafc;}' ...
            '.sheet{max-width:860px;margin:auto;background:#fff;border:1px solid #cbd5e1;border-radius:10px;padding:24px;box-shadow:0 4px 12px rgba(0,0,0,0.08);}' ...
            '.header{display:flex;justify-content:space-between;align-items:center;border-bottom:2px solid #0f172a;padding-bottom:12px;}' ...
            '.banner{background:%s;color:#fff;padding:12px 16px;border-radius:6px;font-size:16px;font-weight:bold;margin:16px 0;}' ...
            '.grid{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-bottom:16px;}' ...
            '.card{border:1px solid #e2e8f0;border-radius:6px;padding:12px;background:#f8fafc;}' ...
            '.card h3{margin:0 0 8px 0;font-size:14px;color:#0f172a;border-bottom:1px solid #cbd5e1;padding-bottom:4px;}' ...
            '.eye-grid{display:grid;grid-template-columns:1fr 1fr 1fr;gap:12px;text-align:center;margin:14px 0;}' ...
            '.eye-grid img{width:230px;height:230px;object-fit:cover;border-radius:6px;border:1px solid #94a3b8;}' ...
            '.img-box{width:230px;height:230px;margin:auto;display:flex;align-items:center;justify-content:center;background:#e2e8f0;border-radius:6px;color:#475569;font-size:13px;}' ...
            '.meta{font-size:11px;color:#475569;margin-top:6px;line-height:1.4;}' ...
            '.footer{margin-top:18px;padding-top:12px;border-top:1px dashed #94a3b8;font-size:11px;color:#475569;}' ...
            '@media print{.no-print{display:none;}body{background:#fff;margin:0;}.sheet{box-shadow:none;border:none;}}' ...
            '</style></head><body><div class="sheet">' ...
            '<div class="header">' ...
            '<div><h1 style="margin:0;font-size:22px;">RuralVision AI</h1>' ...
            '<div style="font-size:13px;color:#475569;">Tele-Ophthalmology Screening &amp; Clinical Referral Slip</div>' ...
            '<div style="font-size:12px;color:#0f172a;margin-top:4px;"><strong>Record ID:</strong> %s &nbsp;|&nbsp; <strong>Date:</strong> %s &nbsp;|&nbsp; <strong>Camp:</strong> RV-TN-01</div></div>' ...
            '<div style="text-align:center;">%s<div style="font-size:10px;color:#475569;margin-top:2px;">Scan for EHR Link</div></div>' ...
            '</div>' ...
            '<div class="banner">%s</div>' ...
            '%s' ...
            '<div class="grid">' ...
            '<div class="card"><h3>Patient Profile</h3>' ...
            '<strong>Name:</strong> %s<br><strong>Age:</strong> %.0f yrs<br><strong>Diabetes Duration:</strong> %.1f yrs<br><strong>Previous DR Status:</strong> %s</div>' ...
            '<div class="card"><h3>Systemic Risk Multipliers</h3>' ...
            '<strong>HbA1c:</strong> %.1f %%<br><strong>Blood Glucose:</strong> %.0f mg/dL<br><strong>Blood Pressure:</strong> %.0f / %.0f mmHg<br><strong>Worse Eye:</strong> %s</div>' ...
            '</div>' ...
            '<div class="eye-grid">' ...
            '<div class="card"><h3>Left Eye: %s</h3>%s<div class="meta">%s</div></div>' ...
            '<div class="card"><h3>Right Eye: %s</h3>%s<div class="meta">%s</div></div>' ...
            '<div class="card"><h3>Model Attention (Low &rarr; High)</h3>%s<div class="meta">Active Eye: %s<br>Blue = Low Attention | Red/Yellow = High</div></div>' ...
            '</div>' ...
            '<div class="card"><h3>Referral &amp; Follow-Up Plan</h3>' ...
            '<strong>Referred Center:</strong> %s<br>' ...
            '<strong>Recommended Follow-Up Date:</strong> %s<br>' ...
            '<strong>Clinical Action Note:</strong> %s<br>' ...
            '<strong>Hub Doctor Verification:</strong> %s</div>' ...
            '<div class="footer"><strong>Clinical Disclaimer:</strong> Generated by RuralVision AI screening support software (internal prototype evaluation; not yet prospectively clinically validated). Final diagnosis and treatment decisions must be confirmed by a qualified ophthalmologist.</div>' ...
            '<div class="no-print" style="text-align:center;margin-top:16px;"><button onclick="window.print()" style="padding:10px 22px;font-size:14px;font-weight:bold;background:#0f172a;color:#fff;border:none;border-radius:6px;cursor:pointer;">Print / Save as PDF</button></div>' ...
            '</div></body></html>'], ...
            bannerBg, appData.patientID, currentDate, qrSvg, appData.triagePriority, uncertaintyHtml, ...
            pName, ageField.Value, diabetesField.Value, prevInfo, ...
            hba1cField.Value, glucoseField.Value, sysBPField.Value, diaBPField.Value, appData.worseEyeResult, ...
            appData.bilateral.LeftEye.prediction, leftImgTag, leftMeta, ...
            appData.bilateral.RightEye.prediction, rightImgTag, rightMeta, ...
            camImgTag, appData.currentEye, ...
            refCenter, fDate, fNote, docVerifyText);

        fid = fopen(slipFile,'w','n','UTF-8');
        if fid ~= -1
            fprintf(fid,'%s',htmlContent);
            fclose(fid);
        end

        % Log patient automatically to Camp Queue
        logCurrentPatientToQueue(false);

        uialert(fig, ...
            ['Print-ready Clinical Referral Slip saved to:' newline slipFile newline newline 'Open this file in any browser and click "Print / Save as PDF".'], ...
            'Referral Slip Generated');

    end

%% ============================================================
% HELPER FUNCTIONS
% =============================================================

    function svgStr = buildRecordBadgeSVG(idStr)
        seed = sum(double(idStr) .* (1:numel(idStr)));
        rng(seed);
        gridMat = rand(9,9) > 0.48;
        gridMat(1:3,1:3) = [1 1 1; 1 0 1; 1 1 1];
        gridMat(1:3,7:9) = [1 1 1; 1 0 1; 1 1 1];
        gridMat(7:9,1:3) = [1 1 1; 1 0 1; 1 1 1];
        rects = '';
        cellSize = 6;
        for r = 1:9
            for c = 1:9
                if gridMat(r,c)
                    rects = [rects sprintf('<rect x="%d" y="%d" width="%d" height="%d" fill="#0f172a"/>', ...
                        (c-1)*cellSize+3, (r-1)*cellSize+3, cellSize, cellSize)]; %#ok<AGROW>
                end
            end
        end
        svgStr = sprintf('<svg width="60" height="60" viewBox="0 0 60 60" style="border:1px solid #cbd5e1;border-radius:4px;background:#fff;">%s</svg>', rects);
    end

    %% Offline Camp Queue & Hub Sync Dashboard

    function addToCampQueue(~,~)
        logCurrentPatientToQueue(true);
    end

    function logCurrentPatientToQueue(showPopup)

        if strcmp(appData.worseEyeResult,'Not analyzed')
            if showPopup
                uialert(fig,'Please analyze at least one eye before adding to the camp queue.','Screening Incomplete');
            end
            return;
        end

        pName = strtrim(nameField.Value);
        if isempty(pName)
            pName = sprintf('Camp_Patient_%03d', numel(appData.campQueue)+1);
        end

        if startsWith(appData.triagePriority,'RED')
            pRank = 1;
        elseif startsWith(appData.triagePriority,'AMBER')
            pRank = 2;
        else
            pRank = 3;
        end

        entry.Timestamp      = datestr(now,'yyyy-mm-dd HH:MM');
        entry.PatientID      = appData.patientID;
        entry.PatientName    = pName;
        entry.Age            = ageField.Value;
        entry.HbA1c          = hba1cField.Value;
        entry.BP             = sprintf('%.0f/%.0f', sysBPField.Value, diaBPField.Value);
        entry.LeftEye        = appData.bilateral.LeftEye.prediction;
        entry.RightEye       = appData.bilateral.RightEye.prediction;
        entry.WorseEye       = appData.worseEyeResult;
        entry.TriageTier     = appData.triagePriority;
        entry.PriorityRank   = pRank;
        entry.DoctorReview   = appData.doctorReview;
        entry.ReferralCenter = referralField.Value;

        if isempty(appData.campQueue)
            appData.campQueue = entry;
        else
            existingIdx = find(strcmpi({appData.campQueue.PatientName}, pName), 1);
            if ~isempty(existingIdx)
                appData.campQueue(existingIdx) = entry;
            else
                appData.campQueue(end+1) = entry;
            end
        end

        [~, sortIdx] = sort([appData.campQueue.PriorityRank]);
        appData.campQueue = appData.campQueue(sortIdx);

        campQueue = appData.campQueue; %#ok<NASGU>
        save(appData.campQueueFile,'campQueue');

        campDashButton.Text = sprintf('Dashboard (%d)', numel(appData.campQueue));

        if showPopup
            uialert(fig, sprintf('%s (%s) added to Offline Camp Triage Queue (%s).\nTotal Camp Patients Logged: %d', ...
                pName, appData.patientID, appData.triagePriority, numel(appData.campQueue)), 'Camp Queue Updated');
        end

    end

    function openCampDashboard(~,~)

        if isempty(appData.campQueue)
            uialert(fig,'No patients logged in the camp queue yet. Analyze a patient and click "+ Camp Queue".','Camp Queue Empty');
            return;
        end

        q = appData.campQueue;
        totalCount = numel(q);
        redCount   = sum([q.PriorityRank] == 1);
        amberCount = sum([q.PriorityRank] == 2);
        greenCount = sum([q.PriorityRank] == 3);
        referableCount = redCount + amberCount;
        workloadSavedPct = ((totalCount - referableCount) / totalCount) * 100;

        dashFig = uifigure('Name','RuralVision AI - Offline Camp Triage & Hub Sync Dashboard', ...
            'Position',[120 100 1220 620], 'Color',[0.96 0.97 0.98]);

        uilabel(dashFig,'Text','Rural Screening Camp Triage & Hub Ophthalmologist Sync Queue', ...
            'Position',[25 570 900 32],'FontSize',20,'FontWeight','bold');

        kpiText = sprintf(['Total Screened: %d   |   RED Urgent (<2 Wks): %d   |   ' ...
            'AMBER Priority / Incomplete: %d   |   GREEN Routine (Cleared Locally): %d   |   ' ...
            'Hub Specialist Load Reduced: %.1f%%'], ...
            totalCount, redCount, amberCount, greenCount, workloadSavedPct);

        kpiPanel = uipanel(dashFig,'Position',[25 505 1170 50],'BackgroundColor',[1 1 1]);
        uilabel(kpiPanel,'Text',kpiText,'Position',[15 12 1140 25], ...
            'FontSize',13,'FontWeight','bold','FontColor',[0.1 0.25 0.45]);

        tableData = cell(totalCount, 10);
        for k = 1:totalCount
            tableData{k,1}  = q(k).Timestamp;
            tableData{k,2}  = q(k).PatientName;
            tableData{k,3}  = q(k).Age;
            tableData{k,4}  = sprintf('%.1f%%', q(k).HbA1c);
            tableData{k,5}  = q(k).BP;
            tableData{k,6}  = q(k).LeftEye;
            tableData{k,7}  = q(k).RightEye;
            tableData{k,8}  = q(k).WorseEye;
            tableData{k,9}  = q(k).TriageTier;
            tableData{k,10} = q(k).DoctorReview;
        end

        colNames = {'Time','Patient Name','Age','HbA1c','BP','Left Eye','Right Eye','Worse Eye','Triage Urgency','Hub Review'};
        campTable = uitable(dashFig,'Data',tableData,'ColumnName',colNames, ...
            'Position',[25 90 1170 400],'FontSize',12, ...
            'ColumnWidth',{125,130,50,65,75,115,115,155,230,105});

        for k = 1:totalCount
            if q(k).PriorityRank == 1
                addStyle(campTable, uistyle('BackgroundColor',[1.0 0.88 0.88],'FontWeight','bold'), 'row', k);
            elseif q(k).PriorityRank == 2
                addStyle(campTable, uistyle('BackgroundColor',[1.0 0.95 0.82]), 'row', k);
            else
                addStyle(campTable, uistyle('BackgroundColor',[0.88 0.98 0.90]), 'row', k);
            end
        end

        uibutton(dashFig,'push','Text','Export Prioritized Hub Sync CSV', ...
            'Position',[25 30 250 40],'FontWeight','bold', ...
            'BackgroundColor',[0.12 0.45 0.75],'FontColor',[1 1 1], ...
            'ButtonPushedFcn',@exportCampCSV);

        uibutton(dashFig,'push','Text','Close Dashboard', ...
            'Position',[1045 30 150 40], ...
            'ButtonPushedFcn',@(~,~) close(dashFig));

        function exportCampCSV(~,~)
            csvFile = fullfile(resultsFolder, sprintf('Hub_Priority_Sync_%s.csv', datestr(now,'yyyymmdd_HHMMSS')));
            T = struct2table(q);
            writetable(T, csvFile);
            uialert(dashFig, ['Prioritized Hub Referral CSV exported to:' newline csvFile], 'Hub Sync Exported');
        end

    end

    function resetForNextPatient(~,~)

        appData.patientID = sprintf('RV-%s-%04d', datestr(now,'yyyy'), randi([1000 9999]));
        nameField.Value = '';
        ageField.Value = 45;
        diabetesField.Value = 5;
        hba1cField.Value = 7.0;
        glucoseField.Value = 140;
        sysBPField.Value = 120;
        diaBPField.Value = 80;
        previousDateField.Value = 'Not available';
        previousStatusDrop.Value = 'Not available';
        previousNotesField.Value = {''};
        followUpDateField.Value = '';
        followUpNoteField.Value = '';
        referralField.Value = '';

        appData.currentImage = [];
        appData.currentEye = 'Left Eye';
        eyeDrop.Value = 'Left Eye';
        appData.currentQuality = 'Not checked';
        appData.prediction = 'Not analyzed';
        appData.confidence = 0;
        appData.scoreMargin = 0;
        appData.gradcam = [];
        appData.doctorReview = 'Not reviewed';
        appData.doctorName = '';
        appData.doctorNotes = '';
        appData.prescription = '';
        appData.bilateral.LeftEye  = struct('quality','Not checked','prediction','Not analyzed','confidence',0,'margin',0,'image',[],'gradcam',[]);
        appData.bilateral.RightEye = struct('quality','Not checked','prediction','Not analyzed','confidence',0,'margin',0,'image',[],'gradcam',[]);
        appData.worseEyeResult = 'Not analyzed';
        appData.triagePriority = 'Pending Screening';
        appData.triageSummary  = 'Screen both eyes to compute bilateral systemic-ocular triage.';

        cla(imageAxes);
        title(imageAxes, 'Upload Left Eye', 'FontSize', 11);
        cla(gradAxes);
        qualityLabel.FontColor = [0 0 0];
        qualityLabel.Text = 'Not checked';
        resultLabel.FontColor  = [0 0 0];
        resultLabel.Text = 'Not analyzed';
        confidenceLabel.Text = '0 %';
        reportArea.Value = {''};
        statusLabel.FontColor = [0 0 0];
        statusLabel.Text = ['Ready for next camp patient (ID: ' appData.patientID ').'];

    end

    %% Bilateral, Uncertainty-Aware & Systemic-Ocular Clinical Triage

    function evaluateClinicalTriage()

        leftGrade  = appData.bilateral.LeftEye.prediction;
        rightGrade = appData.bilateral.RightEye.prediction;

        leftDone  = ~strcmp(leftGrade,'Not analyzed');
        rightDone = ~strcmp(rightGrade,'Not analyzed');
        bothEyesScreened = leftDone && rightDone;

        leftRank  = gradeSeverityRank(leftGrade);
        rightRank = gradeSeverityRank(rightGrade);
        maxRank   = max(leftRank, rightRank);

        isUncertain = contains(leftGrade,'UNCERTAIN','IgnoreCase',true) || ...
                      contains(rightGrade,'UNCERTAIN','IgnoreCase',true);

        if maxRank < 0 && ~isUncertain
            appData.worseEyeResult = 'Not analyzed';
            appData.triagePriority = 'Pending Screening';
            return;
        end

        if isUncertain && maxRank < 2
            appData.worseEyeResult = 'Uncertain AI Grade - Specialist Review';
            appData.triagePriority = 'AMBER - UNCERTAIN SCAN (Refer Ophthalmologist)';
            statusLabel.FontColor  = [0.80 0.35 0.00];
            appData.triageSummary  = sprintf('Low model confidence (<55%% or narrow class margin). Left: %s | Right: %s', leftGrade, rightGrade);
            followUpDateField.Value = datestr(datetime('now') + days(30), 'yyyy-mm-dd');
            followUpNoteField.Value = 'AI confidence below safety threshold; route to hub ophthalmologist for manual grading.';
            statusLabel.Text = [appData.triagePriority '  ||  ' appData.triageSummary];
            return;
        end

        if leftRank >= rightRank && leftDone
            appData.worseEyeResult = [leftGrade ' (Left Eye)'];
        else
            appData.worseEyeResult = [rightGrade ' (Right Eye)'];
        end

        riskFactors = {};
        if hba1cField.Value >= 8.0
            riskFactors{end+1} = sprintf('Uncontrolled HbA1c (%.1f%%)', hba1cField.Value);
        end
        if sysBPField.Value >= 140 || diaBPField.Value >= 90
            riskFactors{end+1} = sprintf('Hypertension (%.0f/%.0f mmHg)', sysBPField.Value, diaBPField.Value);
        end
        if diabetesField.Value >= 10
            riskFactors{end+1} = sprintf('Long DM Duration (%.0f yrs)', diabetesField.Value);
        end

        prevRank = gradeSeverityRank(previousStatusDrop.Value);
        if prevRank >= 0 && (maxRank - prevRank) >= 2
            riskFactors{end+1} = sprintf('Rapid Progression (%s -> %s)', previousStatusDrop.Value, appData.worseEyeResult);
        end

        if isempty(riskFactors)
            riskText = 'None flagged';
        else
            riskText = strjoin(riskFactors, '; ');
        end

        % Urgent cases (Severe/PDR or Escalated Moderate) escalate immediately even if 1 eye done
        if maxRank >= 3
            appData.triagePriority = 'RED - URGENT REFERRAL (< 2 Weeks)';
            statusLabel.FontColor = [0.75 0.05 0.05];
            followUpDateField.Value = datestr(datetime('now') + days(14), 'yyyy-mm-dd');
            autoNote = 'Urgent retina specialist evaluation within 2 weeks (sight-threatening DR).';
        elseif maxRank == 2 && ~isempty(riskFactors)
            appData.triagePriority = 'RED - ESCALATED REFERRAL (< 2 Weeks)';
            statusLabel.FontColor = [0.75 0.05 0.05];
            followUpDateField.Value = datestr(datetime('now') + days(14), 'yyyy-mm-dd');
            autoNote = 'Moderate NPDR escalated due to systemic risk factors; refer within 2 weeks.';
        elseif ~bothEyesScreened
            % Clinical Safety Guard: Never clear as GREEN without screening BOTH eyes
            missingEye = 'Right Eye';
            if ~leftDone, missingEye = 'Left Eye'; end
            appData.triagePriority = sprintf('AMBER - INCOMPLETE: Screen %s Before Clearance', missingEye);
            statusLabel.FontColor = [0.80 0.45 0.00];
            followUpDateField.Value = datestr(datetime('now'), 'yyyy-mm-dd');
            autoNote = sprintf('Only one eye screened so far. Capture %s to complete bilateral triage.', missingEye);
        elseif maxRank == 2
            appData.triagePriority = 'AMBER - PRIORITY REFERRAL (< 1 Month)';
            statusLabel.FontColor = [0.80 0.45 0.00];
            followUpDateField.Value = datestr(datetime('now') + days(30), 'yyyy-mm-dd');
            autoNote = 'Referable Moderate NPDR; schedule ophthalmologist review within 4 weeks.';
        elseif maxRank == 1 && ~isempty(riskFactors)
            appData.triagePriority = 'AMBER - CLOSE MONITORING (6 Months)';
            statusLabel.FontColor = [0.80 0.45 0.00];
            followUpDateField.Value = datestr(datetime('now') + days(180), 'yyyy-mm-dd');
            autoNote = 'Mild NPDR with elevated systemic risk; tighten glycemic/BP control & re-screen in 6 months.';
        else
            appData.triagePriority = 'GREEN - ROUTINE ANNUAL SCREENING (12 Months)';
            statusLabel.FontColor = [0.05 0.50 0.15];
            followUpDateField.Value = datestr(datetime('now') + days(365), 'yyyy-mm-dd');
            autoNote = 'Both eyes cleared with no referable DR; repeat annual retinal screening in 12 months.';
        end

        appData.triageSummary = sprintf( ...
            'Worse Eye: %s | Left: %s | Right: %s | Systemic Multipliers: %s', ...
            appData.worseEyeResult, leftGrade, rightGrade, riskText);

        followUpNoteField.Value = autoNote;

        statusLabel.Text = [appData.triagePriority '  ||  ' appData.triageSummary];

    end

    function r = gradeSeverityRank(label)

        cleanLabel = lower(strtrim(label));
        if contains(cleanLabel,'proliferative') || contains(cleanLabel,'proliferate')
            r = 4;
        elseif contains(cleanLabel,'severe')
            r = 3;
        elseif contains(cleanLabel,'moderate')
            r = 2;
        elseif contains(cleanLabel,'mild')
            r = 1;
        elseif contains(cleanLabel,'no dr') || contains(cleanLabel,'no apparent dr')
            r = 0;
        else
            r = -1;
        end

    end

    function text = modelStatusText()

        if modelLoaded
            text = 'Trained model loaded';
        else
            text = 'Model not trained yet';
        end

    end

    function result = convertPrediction(label)

        switch lower(strrep(label,'_',' '))

            case 'no dr'
                result = 'No Apparent DR';

            case 'mild'
                result = 'Mild NPDR';

            case 'moderate'
                result = 'Moderate NPDR';

            case 'severe'
                result = 'Severe NPDR';

            case 'proliferate dr'
                result = 'Proliferative DR';

            otherwise
                result = label;

        end

    end

    function quality = checkImageQuality(I)

        I = im2double(I);

        if size(I,3) == 3
            gray = rgb2gray(I);
        else
            gray = I;
        end

        brightness = mean(gray(:))*255;
        contrast   = std(gray(:))*255;

        % Retinal field-of-view coverage check
        fovRatio = sum(gray(:) > 0.06) / numel(gray);

        % Laplacian focus sharpness estimate
        laplacianKernel = [0 1 0; 1 -4 1; 0 1 0];
        lap = imfilter(gray, laplacianKernel, 'replicate');
        sharpness = var(lap(:));

        if brightness < 25
            quality.good = false;
            quality.text = 'Coach: Too Dark — Increase flash/room light & recapture';
        elseif brightness > 245
            quality.good = false;
            quality.text = 'Coach: Overexposed Glare — Reduce illumination & angle slightly';
        elseif fovRatio < 0.45
            quality.good = false;
            quality.text = 'Coach: Off-Center / Eyelid Block — Move closer & align pupil';
        elseif contrast < 10
            quality.good = false;
            quality.text = 'Coach: Hazy / Media Opacity — Clean camera lens & re-center';
        elseif sharpness < 0.0002
            quality.good = false;
            quality.text = 'Coach: Motion Blur — Stabilize chinrest, hold still & tap focus';
        else
            quality.good = true;
            quality.text = sprintf('Acceptable (Focus: %.4f | Light: %.0f)', sharpness, brightness);
        end

    end

    function showGradCAM(I,camMap)

        cla(gradAxes);

        imshow(I,'Parent',gradAxes);

        hold(gradAxes,'on');

        h = imagesc( ...
            gradAxes, ...
            imresize(camMap,size(I,[1 2])));

        h.AlphaData = 0.42;

        title(gradAxes, 'Grad-CAM Attention', 'FontSize', 11);

        hold(gradAxes,'off');

    end

end