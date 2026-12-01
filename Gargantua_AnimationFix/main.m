function main
% MAIN  Gargantua time-machine project | MEU3003 Numerical Analysis
%
% Run this file by typing:   main
%
% USER INPUTS: desired time gained (years), maximum ship time (days).
% MODEL: prograde circular orbit only, four burns, station-to-station.
% ENGINEERING METHODS: RK4, finite search and Golden-section minimization.
%
% All astronomy/engine values are fixed below. Change them only if your
% team decides to use different assumptions. They are NOT film-verified
% spacecraft/engine specifications.

clc;
cfg = missionSettings();

%% ---- Dashboard: presentation only; solver and settings stay separate ----
colors.background = [0.95 0.96 0.98];
colors.ink = [0.10 0.16 0.25];
colors.muted = [0.24 0.29 0.36];
colors.blue = [0.12 0.35 0.72];
colors.green = [0.08 0.43 0.34];
colors.orange = [0.65 0.32 0.10];

screen = get(groot,'ScreenSize');
windowW = min(1320,screen(3)-80);
windowH = min(900,screen(4)-100);
app = uifigure('Name','GARGANTUA | Mission Designer', ...
    'Position',[screen(1)+(screen(3)-windowW)/2 ...
                screen(2)+(screen(4)-windowH)/2 windowW windowH], ...
    'Color',colors.background,'AutoResizeChildren','off','Tag','GargantuaDashboard');
% Keep the dashboard readable even when the MATLAB desktop uses dark mode.
if isprop(app,'Theme'), app.Theme = 'light'; end
root = uigridlayout(app,[3 1],'RowHeight',{72,'1x',24}, ...
    'Padding',[20 12 20 16],'RowSpacing',12, ...
    'BackgroundColor',colors.background,'Scrollable','on');

header = uigridlayout(root,[2 2],'RowHeight',{36,24}, ...
    'ColumnWidth',{'1x',130},'Padding',[0 0 0 0], ...
    'RowSpacing',2,'BackgroundColor',colors.background);
header.Layout.Row = 1;
uiLabel(header,'GARGANTUA',1,1,'FontSize',27,'FontWeight','bold', ...
    'FontColor',colors.ink);
uiLabel(header,'Time dilation near a black hole · Minimum-fuel round trip',2,1, ...
    'FontColor',colors.muted);
closeBtn = uibutton(header,'Text','Close window','FontName','Malgun Gothic', ...
    'ButtonPushedFcn',@(~,~) delete(app));
closeBtn.Layout.Row = 1; closeBtn.Layout.Column = 2;

body = uigridlayout(root,[1 2],'ColumnWidth',{282,'1x'}, ...
    'Padding',[0 0 0 0],'ColumnSpacing',16, ...
    'BackgroundColor',colors.background);
body.Layout.Row = 2;

% 1. Only the two user-controlled mission requirements appear here.
leftPanel = uipanel(body,'BackgroundColor','white','BorderType','none');
leftPanel.Layout.Row = 1; leftPanel.Layout.Column = 1;
left = uigridlayout(leftPanel,[14 1], ...
    'RowHeight',{30,46,24,42,40,24,42,40,48,42,22,100,'1x',30}, ...
    'Padding',[18 16 18 18],'RowSpacing',8, ...
    'BackgroundColor','white','Scrollable','on');
uiLabel(left,'01  Mission inputs',1,1,'FontSize',18,'FontWeight','bold');
uiLabel(left,'Set a time-gain target and a limit on time aboard the ship.', ...
    2,1,'WordWrap','on','FontColor',colors.muted);
uiLabel(left,'Target time gain [years]',3,1,'FontWeight','bold');
inputGain = uieditfield(left,'numeric','Value',100,'Limits',[0 Inf], ...
    'ValueDisplayFormat','%.6g','FontSize',21,'FontName','Malgun Gothic', ...
    'ValueChangedFcn',@inputsChanged,'Tag','TargetGainInput');
inputGain.Layout.Row = 4;
uiLabel(left,'Time gain = station elapsed time − ship elapsed time',5,1, ...
    'WordWrap','on','FontSize',12,'FontColor',colors.muted);
uiLabel(left,'Maximum ship time [days]',6,1,'FontWeight','bold');
inputDays = uieditfield(left,'numeric','Value',30.4375,'Limits',[1e-9 Inf], ...
    'ValueDisplayFormat','%.6g','FontSize',21,'FontName','Malgun Gothic', ...
    'ValueChangedFcn',@inputsChanged,'Tag','ShipDaysInput');
inputDays.Layout.Row = 7;
uiLabel(left,'Maximum time experienced aboard, from departure to return.',8,1, ...
    'WordWrap','on','FontSize',12,'FontColor',colors.muted);
runBtn = uibutton(left,'push','Text','Find a mission', ...
    'FontName','Malgun Gothic','FontSize',15,'FontWeight','bold', ...
    'BackgroundColor',colors.blue,'FontColor','white', ...
    'ButtonPushedFcn',@runOptimization,'Tag','RunOptimization');
runBtn.Layout.Row = 9;
uiLabel(left,'The search may take a moment. Results appear when it finishes.', ...
    10,1,'WordWrap','on','FontSize',12,'FontColor',colors.muted);
uiLabel(left,'Flight sequence',11,1,'FontWeight','bold');
uiLabel(left,sprintf('B1  Depart station\nB2  Enter circular orbit → stay\nB3  Leave circular orbit\nB4  Return and dock'), ...
    12,1,'FontSize',13,'FontColor',colors.muted);
uiLabel(left,'See Model assumptions for fixed settings.',14,1, ...
    'FontSize',11,'FontColor',colors.muted,'WordWrap','on');

% 2. Four readable results, with optional technical detail below.
right = uigridlayout(body,[5 1], ...
    'RowHeight',{28,168,42,'1x',42},'Padding',[0 0 0 0], ...
    'RowSpacing',10,'BackgroundColor',colors.background);
right.Layout.Row = 1; right.Layout.Column = 2;
uiLabel(right,'02  Mission results',1,1,'FontSize',18,'FontWeight','bold');
cards = uigridlayout(right,[2 2],'RowHeight',{'1x','1x'}, ...
    'ColumnWidth',{'1x','1x'},'Padding',[0 0 0 0], ...
    'RowSpacing',8,'ColumnSpacing',8,'BackgroundColor',colors.background);
cards.Layout.Row = 2;
shipValue = metricCard(cards,1,1,'Ship elapsed time [days]',colors.blue,'ShipTimeValue');
stationValue = metricCard(cards,1,2,'Station elapsed time [years]',colors.ink,'StationTimeValue');
gainValue = metricCard(cards,2,1,'Time gain [years] · station − ship',colors.green,'GainValue');
fuelValue = metricCard(cards,2,2,'Required propellant [kg]',colors.orange,'FuelValue');
statusLabel = uiLabel(right,'Ready · Set your requirements, then select Find a mission.',3,1, ...
    'WordWrap','on','FontColor',colors.muted,'Tag','MissionStatus');

tabs = uitabgroup(right,'Tag','ResultTabs');
tabs.Layout.Row = 4;
fullTab = uitab(tabs,'Title','Full trajectory');
zoomTab = uitab(tabs,'Title','Black hole close-up');
detailTab = uitab(tabs,'Title','Detailed results');
assumptionTab = uitab(tabs,'Title','Model assumptions');

fullGrid = uigridlayout(fullTab,[2 1],'RowHeight',{'1x',40}, ...
    'Padding',[12 8 12 12],'BackgroundColor','white');
ax = uiaxes(fullGrid,'FontName','Malgun Gothic','FontSize',11);
ax.Layout.Row = 1;
uiLabel(fullGrid,'Radial-log display: near-hole detail is enlarged; angles are preserved, distances are not linear. B1/B4 share the station.', ...
    2,1,'WordWrap','on','FontSize',12,'FontColor',colors.muted);
zoomGrid = uigridlayout(zoomTab,[2 1],'RowHeight',{'1x',40}, ...
    'Padding',[12 8 12 12],'BackgroundColor','white');
axZoom = uiaxes(zoomGrid,'FontName','Malgun Gothic','FontSize',11);
axZoom.Layout.Row = 1;
uiLabel(zoomGrid,'Different scale; only the near-hole segment is shown. The green ring marks the circular orbit.', ...
    2,1,'WordWrap','on','FontSize',12,'FontColor',colors.muted);
detailGrid = uigridlayout(detailTab,[1 1],'Padding',[12 12 12 12], ...
    'BackgroundColor','white');
resultText = uitextarea(detailGrid,'Editable','off','FontName','Malgun Gothic', ...
    'FontSize',14,'BackgroundColor','white','Tag','ResultDetails', ...
    'Value',{'No results yet.'; ...
             'After a run, inspect the radius, energy, revolutions, and achieved time requirements here.'});
assumptionGrid = uigridlayout(assumptionTab,[1 1],'Padding',[12 12 12 12], ...
    'BackgroundColor','white');
uitextarea(assumptionGrid,'Editable','off','FontName','Malgun Gothic', ...
    'FontSize',14,'BackgroundColor','white','Value',assumptionLines(cfg));

actions = uigridlayout(right,[1 2],'ColumnWidth',{'1x','1x'}, ...
    'Padding',[0 0 0 0],'BackgroundColor',colors.background);
actions.Layout.Row = 5;
playBtn = uibutton(actions,'push','Text','Play mission animation', ...
    'FontName','Malgun Gothic','FontSize',13,'Enable','off', ...
    'ButtonPushedFcn',@playMission,'Tag','PlayMission');
playBtn.Layout.Column = 1;
exportBtn = uibutton(actions,'push','Text','Save results · PNG + CSV', ...
    'FontName','Malgun Gothic','FontSize',13,'Enable','off', ...
    'ButtonPushedFcn',@saveResults,'Tag','SaveResults');
exportBtn.Layout.Column = 2;
uiLabel(root,'Symmetric transfers · Prograde circular orbit · Four impulsive burns | Best candidate found; no global-optimum guarantee.', ...
    3,1,'FontSize',11,'FontColor',colors.muted,'WordWrap','on');

best = [];
resetResults('Run a search to view the trajectory.');
app.SizeChangedFcn = @resizeDashboard;
resizeDashboard();

    function resizeDashboard(~,~)
        % Keep plots large; scroll instead of shrinking all text on small screens.
        if app.Position(3) < 950
            body.ColumnWidth = {'1x'};
            body.RowHeight = {620,720};
            leftPanel.Layout.Row = 1; leftPanel.Layout.Column = 1;
            right.Layout.Row = 2; right.Layout.Column = 1;
            root.RowHeight = {72,1356,40};
        else
            body.RowHeight = {'1x'};
            right.Layout.Row = 1; right.Layout.Column = 2;
            body.ColumnWidth = {282,'1x'};
            if app.Position(4) < 760
                root.RowHeight = {72,620,40};
            else
                root.RowHeight = {72,'1x',24};
            end
        end
    end

    function inputsChanged(~,~)
        % Never label an old solution with newly edited requirements.
        best = [];
        resetResults('Inputs changed. Run the search again.');
        resultText.Value = {'Previous results were cleared because the inputs changed.'; ...
                            'Select Find a mission to calculate with the new requirements.'};
        statusLabel.Text = 'Inputs changed · Run the search again with the new requirements.';
        statusLabel.FontColor = colors.muted;
    end

    function resetResults(message)
        shipValue.Text = '—'; stationValue.Text = '—';
        gainValue.Text = '—'; fuelValue.Text = '—';
        playBtn.Enable = 'off'; exportBtn.Enable = 'off';
        for targetAx = [ax axZoom]
            cla(targetAx);
            legend(targetAx,'off');
            axis(targetAx,'equal');
            grid(targetAx,'on');
            xlabel(targetAx,'x / r_g'); ylabel(targetAx,'y / r_g');
            title(targetAx,message,'FontSize',12,'FontWeight','normal');
        end
    end

    function runOptimization(~,~)
        cfg.targetYears = inputGain.Value;
        cfg.maxShipYears = inputDays.Value/365.25;
        if ~isfinite(cfg.targetYears) || cfg.targetYears<0 || ...
                ~isfinite(cfg.maxShipYears) || cfg.maxShipYears<=0
            uialert(app,'Enter a finite, nonnegative time gain and a finite, positive ship-time limit.', ...
                'Check inputs');
            return;
        end
        best = [];
        resetResults('Searching for a feasible trajectory…');
        runBtn.Enable = 'off';
        inputGain.Enable = 'off'; inputDays.Enable = 'off';
        runBtn.Text = 'Searching…';
        statusLabel.Text = 'Searching · Comparing feasible trajectories and propellant requirements.';
        statusLabel.FontColor = colors.blue;
        resultText.Value = {'Search in progress. Detailed results will appear when it finishes.'};
        drawnow;
        if ~isvalid(app), return; end
        try
            [candidate,info] = kerrOptimize(cfg);
            if ~isvalid(app), return; end
            best = candidate;
            if candidate.ok
                resultText.Value = reportLines(candidate,cfg,info);
                shipValue.Text = sprintf('%.6g',candidate.shipYears*365.25);
                stationValue.Text = sprintf('%.7g',candidate.stationYears);
                gainValue.Text = sprintf('%.7g',candidate.gainYears);
                fuelValue.Text = regexprep(sprintf('%.0f',candidate.fuel.mFuel), ...
                    '\d(?=(\d{3})+$)','$0,');
                statusLabel.Text = sprintf('Complete · Candidate meets the %.6g-year gain target and %.6g-day ship-time limit.', ...
                    cfg.targetYears,cfg.maxShipYears*365.25);
                statusLabel.FontColor = colors.green;
                plotTrajectory(ax,candidate,cfg,'full');
                plotTrajectory(axZoom,candidate,cfg,'zoom');
                title(ax,'Full mission · radial-log overview','FontSize',13,'Color',colors.ink);
                title(axZoom,'Orbit, ISCO and horizon · linear close-up','FontSize',13,'Color',colors.ink);
                % Burn roles are explained at left; keep this legend compact.
                names = {'Approach','Circular orbit','Return', ...
                    'Event horizon','Prograde ISCO','Space station'};
                handles = gobjects(1,numel(names));
                for j = 1:numel(names)
                    handles(j) = findobj(ax,'DisplayName',names{j});
                end
                legend(ax,handles,{'Approach','Circular orbit','Return','Event horizon','ISCO','Station'}, ...
                    'NumColumns',3,'FontSize',11,'Location','southoutside', ...
                    'TextColor',colors.ink,'Color','white');
                tabs.SelectedTab = fullTab;
                playBtn.Enable = 'on'; exportBtn.Enable = 'on';
            else
                resultText.Value = {'No feasible candidate was found in the current search domain.'; ...
                    ''; ['Reason: ' candidate.reason]; ...
                    sprintf('Mission evaluations: %d',info.evaluated); ''; ...
                    'Try a smaller time-gain target or a longer ship-time limit.'; ...
                    'This does not prove that the mission is impossible for every possible trajectory.'};
                resetResults('No feasible trajectory to display.');
                statusLabel.Text = 'No candidate · Adjust the time requirements. See Detailed results for the reason.';
                statusLabel.FontColor = colors.orange;
                tabs.SelectedTab = detailTab;
            end
        catch ME
            if ~isvalid(app), return; end
            best = [];
            resetResults('Calculation or display error.');
            statusLabel.Text = 'Error · See Detailed results for the error message.';
            statusLabel.FontColor = colors.orange;
            resultText.Value = {'Calculation or display error'; ''; ME.message};
            tabs.SelectedTab = detailTab;
            uialert(app,ME.message,'Calculation error');
        end
        if isvalid(app)
            runBtn.Enable = 'on'; runBtn.Text = 'Find a mission';
            inputGain.Enable = 'on'; inputDays.Enable = 'on';
        end
    end

    function playMission(~,~)
        if isempty(best) || ~best.ok, return; end
        kerrPresentation(best,cfg);
    end

    function saveResults(~,~)
        if isempty(best) || ~best.ok, return; end
        fid = -1; fig = [];
        try
            if ~exist(cfg.outputDir,'dir'), mkdir(cfg.outputDir); end
            fid = fopen(fullfile(cfg.outputDir,'mission_results.csv'),'w');
            if fid == -1
                error('main:ExportOpenFailed','Cannot open the results CSV file. Check the output folder.');
            end
            fprintf(fid,'Parameter,Value\n');
            fprintf(fid,'Target gain (years),%.12g\n',cfg.targetYears);
            fprintf(fid,'Maximum ship time (years),%.12g\n',cfg.maxShipYears);
            fprintf(fid,'Orbit radius (rg),%.12g\n',best.rc);
            fprintf(fid,'Circular revolutions,%.12g\n',best.circleRevs);
            fprintf(fid,'Ship time (years),%.12g\n',best.shipYears);
            fprintf(fid,'Station time (years),%.12g\n',best.stationYears);
            fprintf(fid,'Net time gained (years),%.12g\n',best.gainYears);
            fprintf(fid,'Fuel mass (kg),%.12g\n',best.fuel.mFuel);
            fprintf(fid,'Estimated propellant cost (USD),%.12g\n',best.costUSD);
            fclose(fid); fid = -1;
            fig = figure('Visible','off','Color','w','Position',[100 100 900 700]);
            axSave = axes(fig);
            plotTrajectory(axSave,best,cfg,'full');
            title(axSave,'Gargantua: radial-log overview (not a linear distance scale)', ...
                'Color',colors.ink);
            exportgraphics(fig,fullfile(cfg.outputDir,'mission_trajectory.png'),'Resolution',180);
            close(fig); fig = [];
            statusLabel.Text = ['Saved · ' cfg.outputDir];
            statusLabel.FontColor = colors.green;
            statusLabel.Tooltip = cfg.outputDir;
        catch ME
            if fid ~= -1, fclose(fid); end
            if ~isempty(fig) && isgraphics(fig), close(fig); end
            if isvalid(app)
                statusLabel.Text = 'Save failed · Check folder or file permissions.';
                statusLabel.FontColor = colors.orange;
                uialert(app,ME.message,'Save error');
            end
        end
    end
end

function label = uiLabel(parent,text,row,column,varargin)
% Shared typography; row/column placement stays visible in the UI code.
label = uilabel(parent,'Text',text,'FontName','Malgun Gothic', ...
    'FontSize',13,'FontColor',[0.10 0.16 0.25],varargin{:});
label.Layout.Row = row;
label.Layout.Column = column;
end

function value = metricCard(parent,row,column,caption,color,tag)
panel = uipanel(parent,'BackgroundColor','white','BorderType','none');
panel.Layout.Row = row; panel.Layout.Column = column;
grid = uigridlayout(panel,[2 1],'RowHeight',{22,'1x'}, ...
    'Padding',[16 8 16 8],'RowSpacing',0,'BackgroundColor','white');
uiLabel(grid,caption,1,1,'FontSize',12,'FontColor',[0.24 0.29 0.36]);
value = uiLabel(grid,'—',2,1,'FontSize',25,'FontWeight','bold', ...
    'FontColor',color,'Tag',tag);
end

function lines = assumptionLines(cfg)
% Read shared settings for display without changing them.
lines = {'Fixed model · Assumptions for this calculation'; ''; ...
    sprintf('Black hole mass: %.6g solar masses',cfg.Msolar); ...
    sprintf('Black hole spin a: %.16g',cfg.a); ...
    sprintf('Spacecraft dry mass: %.8g kg (excluding propellant)',cfg.mDry); ...
    sprintf('Exhaust speed: %.6g c (fraction of the speed of light)',cfg.ve/cfg.c); ...
    sprintf('Station radius: %.6g r_g',cfg.rStation); ...
    sprintf('Assumed propellant price: %.6g USD/kg',cfg.fuelPriceUSDperKg); ''; ...
    'r_g = GM/c^2. Time and radius calculations use natural units.'; ''; ...
    'The spacecraft completes at least one prograde circular revolution.'; ...
    'Approach and return are symmetric transfers, with four impulsive burns in total.'; ...
    'The station is assumed stationary in the coordinate system.'; ''; ...
    'Dry mass, exhaust speed, and propellant price are educational assumptions.'; ...
    'Station-keeping, tidal effects, heat, radiation, and practical propulsion are outside the model.'; ...
    'The displayed cost covers propellant only, not the total cost of a real mission.'; ...
    'The result is the best candidate found within a restricted trajectory family, not a proven global optimum.'};
end

function cfg = missionSettings()
% CONSTANTS AND SIMULATION OPTIONS shared by all function files.
% The astronomical values are Interstellar-inspired; spacecraft, station,
% fuel price and engine specifications are educational assumptions.
cfg.Msolar=1e8;
cfg.a=1-1e-14;
cfg.mDry=100000;
cfg.c=299792458;
cfg.ve=0.15*cfg.c;
cfg.rStation=40;
cfg.fuelPriceUSDperKg=100;

% Physical units and natural-unit conversion factors.
cfg.G=6.67430e-11;
cfg.Msun=1.98847e30;
cfg.yearSeconds=365.25*86400;
cfg.tUnit=cfg.G*(cfg.Msolar*cfg.Msun)/cfg.c^3;
cfg.rUnit=cfg.G*(cfg.Msolar*cfg.Msun)/cfg.c^2;
cfg.geom=kerrGeometry(cfg.a);

% Search/accuracy settings (adjust only after testing convergence).
cfg.nEnergySamples=14;
cfg.nRadiusSamples=48;
cfg.Emax=1.10;
cfg.minEnergyMargin=0.002;
cfg.iscoMargin=5e-4;
cfg.maxOrbitFraction=0.75;
cfg.searchSteps=350;
cfg.nSteps=1500;
cfg.goldenIterations=18;
cfg.radiusTolerance=1e-9;
cfg.outputDir=fullfile(pwd,'results');
end

function lines = reportLines(m,cfg,info)
% Technical detail is separate from the four primary result cards.
lines = {'Requirements and results'; ''; ...
    sprintf('Target time gain: %.9g years  →  Achieved: %.9g years',cfg.targetYears,m.gainYears); ...
    sprintf('Ship-time limit: %.9g days  →  Achieved: %.9g days',cfg.maxShipYears*365.25,m.shipYears*365.25); ...
    sprintf('Station elapsed time: %.9g years',m.stationYears); ''; ...
    'Orbit information'; ...
    sprintf('Circular orbit radius rc: %.9f r_g',m.rc); ...
    sprintf('Transfer energy E: %.12g',m.E); ...
    sprintf('Actual circular revolutions: %.6g',m.circleRevs); ...
    'Burns: B1 departure / B2 insertion / B3 exit / B4 docking'; ''; ...
    'Propellant and search'; ...
    sprintf('Required propellant: %.10g kg',m.fuel.mFuel); ...
    sprintf('Estimated propellant cost: %.10g USD (%.6g USD/kg)',m.costUSD,cfg.fuelPriceUSDperKg); ...
    sprintf('Mission evaluations: %d',info.evaluated); ''; ...
    'Return to the station uses angular closure and a fourth matching burn.'; ...
    'Displayed values are rounded. The CSV export includes additional significant digits.'};
end
