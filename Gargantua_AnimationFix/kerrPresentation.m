function kerrPresentation(m,cfg)
% KERRPRESENTATION  Three synchronized views of the computed mission.
% Left: radial-log overview. Center: active phase, linear auto-zoom.
% Right: actual accumulated clocks. Only display coordinates are transformed.
% Circular motion is compressed to 1-2 turns with the correct entry/exit
% angles. Clock data always spans the full computed residence duration.

if ~m.ok
    error('Cannot animate an infeasible mission.');
end
ink = [0.08 0.12 0.19];
muted = [0.22 0.28 0.35];
blue = [0.10 0.36 0.80];
green = [0.05 0.49 0.31];
orange = [0.87 0.30 0.08];
red = [0.78 0.08 0.20];
phaseColors = {blue,green,orange};
phaseNames = {'APPROACH','CIRCULAR ORBIT','RETURN'};
phaseNotes = {'B1 departure → B2 orbit insertion', ...
    'B2 insertion → orbital residence → B3 exit', ...
    'B3 orbit exit → B4 station docking'};
frames = [220 170 220];
boundaries = [0 cumsum(frames)];
totalFrames = sum(frames);
% Cumulative usage changes only at the four instantaneous burns.
fuelAfterBurn = min(m.fuel.mFuel,max(0,[0 cumsum(m.fuel.perBurn(:).')]));
% Match the solver's final totals exactly despite summation roundoff.
fuelAfterBurn(end) = m.fuel.mFuel;
costAfterBurn = fuelAfterBurn*cfg.fuelPriceUSDperKg;
costAfterBurn(end) = m.costUSD;
frameNow = 0;
playTimer = [];
playing = false;
lastPhase = 0;
horizon = cfg.geom.horizon;

% Restore phase boundaries omitted from the concatenated mission arrays.
idsApp = find(m.phase==1);
idsOrb = [idsApp(end); find(m.phase==2)];
idsRet = [idsOrb(end); find(m.phase==3)];
startAngle = m.phi(idsApp(end));
displayCircleAngle = 2*pi + mod(m.circleAngle,2*pi);
paths = cell(1,3);
paths{1} = displayPath(m.r(idsApp),m.phi(idsApp));
orbFraction = linspace(0,1,1200)';
paths{2} = displayPath(m.rc+zeros(size(orbFraction)), ...
    startAngle+displayCircleAngle*orbFraction);
returnAngle = m.phi(idsRet)-(m.circleAngle-displayCircleAngle);
returnAngle(1) = startAngle+displayCircleAngle;
paths{3} = displayPath(m.r(idsRet),returnAngle);
clockIds = {idsApp,idsOrb,idsRet};
for segment = 1:3
    ids = clockIds{segment};
    paths{segment}.clockU = linspace(0,1,numel(ids))';
    paths{segment}.days = m.shipDays(ids);
    paths{segment}.years = m.stationYearsVec(ids);
end

% A fixed, compressed overview retains orientation throughout playback.
allX = []; allY = [];
for segment = 1:3
    [paths{segment}.fullX,paths{segment}.fullY] = ...
        mapRadius(paths{segment}.r,paths{segment}.phi,horizon);
    allX = [allX;paths{segment}.fullX]; %#ok<AGROW>
    allY = [allY;paths{segment}.fullY]; %#ok<AGROW>
end
rhoH = log(2);
allX = [allX;-rhoH;rhoH;log1p(cfg.rStation/horizon)];
allY = [allY;-rhoH;rhoH;0];
fullBounds = paddedBounds(allX,allY);

screen = get(groot,'ScreenSize');
w = min(1540,screen(3)-70); h = min(900,screen(4)-100);
fig = uifigure('Name','GARGANTUA | Mission Playback', ...
    'Position',[screen(1)+(screen(3)-w)/2 screen(2)+(screen(4)-h)/2 w h], ...
    'Color',[0.95 0.96 0.98],'AutoResizeChildren','off', ...
    'Tag','GargantuaPlayback','CloseRequestFcn',@stopAndClose, ...
    'DeleteFcn',@(~,~) disposeTimer());
if isprop(fig,'Theme'), fig.Theme = 'light'; end
root = uigridlayout(fig,[4 1],'RowHeight',{64,'1x',60,32}, ...
    'Padding',[18 12 18 12],'RowSpacing',12,'Scrollable','on', ...
    'BackgroundColor',fig.Color);
header = uigridlayout(root,[2 2],'RowHeight',{32,24}, ...
    'ColumnWidth',{'1x',150},'Padding',[0 0 0 0], ...
    'RowSpacing',2,'BackgroundColor',fig.Color);
header.Layout.Row = 1;
labelAt(header,'GARGANTUA / MISSION PLAYBACK',1,1,22,ink,'bold');
phaseLabel = labelAt(header,'APPROACH',2,1,14,blue,'bold');
phaseLabel.Tag = 'PlaybackPhase';
closeBtn = uibutton(header,'Text','Close playback','FontSize',12, ...
    'FontColor',ink,'ButtonPushedFcn',@stopAndClose);
closeBtn.Layout.Row = 1; closeBtn.Layout.Column = 2;

body = uigridlayout(root,[1 3],'ColumnWidth',{'1x','1x','1x'}, ...
    'Padding',[0 0 0 0],'ColumnSpacing',14,'BackgroundColor',fig.Color);
body.Layout.Row = 2;
fullGrid = viewPanel(body,1,{28,'1x',76});
labelAt(fullGrid,'01  FULL MISSION',1,1,16,ink,'bold');
axFull = uiaxes(fullGrid,'Tag','FullMissionAxes'); axFull.Layout.Row = 2;
styleAxes(axFull,ink);
fullNote = labelAt(fullGrid, ...
    {'Radial-log overview: rho = log(1 + r/r_+).'; ...
     'Angles are preserved; distances are not to scale.'; ...
     'Blue: approach · Green: orbit · Orange: return'},3,1,12,muted,'normal');
fullNote.WordWrap = 'on';

autoGrid = viewPanel(body,2,{28,'1x',76});
labelAt(autoGrid,'02  ACTIVE PHASE',1,1,16,ink,'bold');
axPhase = uiaxes(autoGrid,'Tag','ActivePhaseAxes'); axPhase.Layout.Row = 2;
styleAxes(axPhase,ink);
phaseNote = labelAt(autoGrid,'',3,1,12,muted,'normal');
phaseNote.WordWrap = 'on';

clockGrid = viewPanel(body,3,{28,'1x',128,144,48});
labelAt(clockGrid,'03  TIME DILATION',1,1,16,ink,'bold');
axClock = uiaxes(clockGrid,'Tag','ClockAxes'); axClock.Layout.Row = 2;
styleAxes(axClock,ink);
hold(axClock,'on');
plot(axClock,m.shipDays,m.stationYearsVec,':','Color',[0.57 0.65 0.75], ...
    'LineWidth',1,'HandleVisibility','off');
stationClock = plot(axClock,nan,nan,'Color',blue,'LineWidth',2.5,'DisplayName','Station');
shipClock = plot(axClock,nan,nan,'--','Color',orange,'LineWidth',2,'DisplayName','Ship');
timeMarker = plot(axClock,0,0,'o','MarkerSize',8, ...
    'MarkerFaceColor',red,'MarkerEdgeColor','white','HandleVisibility','off', ...
    'Tag','ClockMarker');
xlabel(axClock,'Ship elapsed time [days]','Color',ink);
ylabel(axClock,'Elapsed time [years]','Color',ink);
title(axClock,'Two clocks, one mission','Color',ink,'FontSize',12);
xlim(axClock,[0 max(m.shipDays(end)*1.03,eps)]);
ylim(axClock,[0 max([m.stationYearsVec(end),m.shipDays(end)/365.25,eps])*1.08]);
lg = legend(axClock,[stationClock shipClock],'Location','northwest','FontSize',11);
lg.TextColor = ink; lg.Color = 'white'; lg.AutoUpdate = 'off';

stats = uigridlayout(clockGrid,[4 2],'RowHeight',{22,30,30,30}, ...
    'ColumnWidth',{'1x','1x'},'Padding',[6 2 6 2], ...
    'RowSpacing',4,'BackgroundColor','white');
stats.Layout.Row = 3;
labelAt(stats,'LIVE CLOCKS',1,1,12,ink,'bold');
labelAt(stats,'Ship [days]',2,1,13,ink,'normal');
shipText = labelAt(stats,'0',2,2,20,blue,'bold'); shipText.Tag = 'LiveShipDays';
labelAt(stats,'Station [years]',3,1,13,ink,'normal');
stationText = labelAt(stats,'0',3,2,20,ink,'bold'); stationText.Tag = 'LiveStationYears';
labelAt(stats,'Time gain [years]',4,1,13,ink,'normal');
gainText = labelAt(stats,'0',4,2,20,green,'bold'); gainText.Tag = 'LiveTimeGain';

% Live cumulative fuel usage, plus the fixed orbit design values.
results = uigridlayout(clockGrid,[5 2],'RowHeight',{22,24,24,24,24}, ...
    'ColumnWidth',{'1x','1x'},'Padding',[6 4 6 4], ...
    'RowSpacing',3,'BackgroundColor','white');
results.Layout.Row = 4;
burnStatus = labelAt(results,'BURNS COMPLETED · 0 / 4',1,[1 2],12,ink,'bold');
burnStatus.Tag = 'CompletedBurns';
labelAt(results,'Fuel used [kg]',2,1,13,ink,'normal');
fuelText = labelAt(results,'0',2,2,14,orange,'bold');
fuelText.Tag = 'MissionPropellant';
fuelText.Tooltip = ['Cumulative propellant consumed. Total required: ' ...
    groupedNumber(m.fuel.mFuel) ' kg.'];
labelAt(results,'Cost so far [USD]',3,1,13,ink,'normal');
costText = labelAt(results,'0',3,2,14,ink,'bold');
costText.Tag = 'MissionCost';
costText.Tooltip = ['Estimated cost of propellant consumed. Total: ' ...
    groupedNumber(m.costUSD) ' USD.'];
labelAt(results,'Orbit radius [r_g]',4,1,13,ink,'normal');
radiusText = labelAt(results,sprintf('%.9f',m.rc),4,2,14,ink,'bold');
radiusText.Tag = 'MissionOrbitRadius';
radiusText.Tooltip = 'Circular-orbit radius in units of GM/c^2.';
labelAt(results,'Total revolutions',5,1,13,ink,'normal');
revsText = labelAt(results,sprintf('%.8g',m.circleRevs),5,2,14,ink,'bold');
revsText.Tag = 'MissionRevolutions';
revsText.Tooltip = 'Actual circular revolutions over the complete mission.';
clockNote = labelAt(clockGrid, ...
    {'Time gain = station time − ship time.'; ...
     'Fuel use increases at the four burns only.'},5,1,12,muted,'normal');
clockNote.WordWrap = 'on';

controls = uigridlayout(root,[2 5],'RowHeight',{30,18}, ...
    'ColumnWidth',{90,90,100,'1x',80},'Padding',[0 0 0 0], ...
    'RowSpacing',4,'BackgroundColor',fig.Color);
controls.Layout.Row = 3;
playBtn = uibutton(controls,'Text','Pause','FontColor',ink, ...
    'ButtonPushedFcn',@togglePlayback,'Tag','PausePlayback');
playBtn.Layout.Row = 1; playBtn.Layout.Column = 1;
replayBtn = uibutton(controls,'Text','Replay','FontColor',ink, ...
    'ButtonPushedFcn',@replay); replayBtn.Layout.Row = 1; replayBtn.Layout.Column = 2;
speed = uidropdown(controls,'Items',{'0.5x speed','1x speed','2x speed','4x speed'}, ...
    'ItemsData',[0.5 1 2 4],'Value',1,'FontColor',ink,'Tag','PlaybackSpeed');
speed.Layout.Row = 1; speed.Layout.Column = 3;
progress = uislider(controls,'Limits',[0 totalFrames],'Value',0, ...
    'MajorTicks',[],'MinorTicks',[],'ValueChangedFcn',@seek,'Tag','PlaybackProgress');
progress.Layout.Row = 1; progress.Layout.Column = 4;
progressText = labelAt(controls,'0%',1,5,13,ink,'bold');
labelAt(controls,'Playback progress · timing is compressed, not real-time',2,[1 5],11,muted,'normal');
foot = labelAt(root,'Circular motion is compressed to 1–2 turns for display; clock values retain the full calculated mission duration.', ...
    4,1,12,ink,'normal');
foot.WordWrap = 'on';

% Static geometry is behind all animated trails.
hold(axFull,'on');
drawReferences(axFull,true);
xlim(axFull,fullBounds(1:2)); ylim(axFull,fullBounds(3:4));
axis(axFull,'equal');
xlabel(axFull,'X: radial-log display','Color',ink);
ylabel(axFull,'Y: radial-log display','Color',ink);
title(axFull,'All phases · fixed overview','Color',ink,'FontSize',12);
fullTrails = gobjects(1,3);
for segment = 1:3
    fullTrails(segment) = plot(axFull,nan,nan,'Color',phaseColors{segment}, ...
        'LineWidth',2.4,'Tag',sprintf('FullTrail%d',segment));
end
shipFull = plot(axFull,nan,nan,'o','MarkerSize',9,'MarkerFaceColor',red, ...
    'MarkerEdgeColor','white','LineWidth',1.2,'Tag','FullShip');
hold(axPhase,'on');
drawReferences(axPhase,false);
activeTrail = plot(axPhase,nan,nan,'LineWidth',2.6,'Tag','ActiveTrail');
shipPhase = plot(axPhase,nan,nan,'o','MarkerSize',10,'MarkerFaceColor',red, ...
    'MarkerEdgeColor','white','LineWidth',1.2,'Tag','PhaseShip');
xlabel(axPhase,'x / r_g (linear)','Color',ink);
ylabel(axPhase,'y / r_g (linear)','Color',ink);
axis(axPhase,'equal');

fig.SizeChangedFcn = @resizePlayback;
resizePlayback();
renderFrame();
if ~isvalid(fig), return; end
playTimer = timer('ExecutionMode','fixedSpacing','Period',0.03, ...
    'BusyMode','drop','TimerFcn',@advance,'ErrorFcn',@timerError, ...
    'Name','GargantuaPlaybackTimer');
setappdata(fig,'PlaybackTimer',playTimer);
playing = true;
start(playTimer);

    function drawReferences(target,compressed)
        theta = linspace(0,2*pi,720);
        if compressed
            rr = @(r) log1p(r/horizon);
        else
            rr = @(r) r;
        end
        fill(target,rr(horizon)*cos(theta),rr(horizon)*sin(theta),ink, ...
            'EdgeColor',ink,'HandleVisibility','off');
        plot(target,rr(cfg.geom.isco)*cos(theta),rr(cfg.geom.isco)*sin(theta),'--', ...
            'Color',[0.62 0.40 0.13],'LineWidth',1.2,'HandleVisibility','off');
        plot(target,rr(m.rc)*cos(theta),rr(m.rc)*sin(theta),':', ...
            'Color',green,'LineWidth',1.2,'HandleVisibility','off');
        plot(target,rr(cfg.rStation),0,'p','MarkerSize',12, ...
            'MarkerFaceColor',green,'MarkerEdgeColor',ink,'HandleVisibility','off');
        if compressed
            text(target,rr(cfg.rStation),0,'  Station (B1 / B4)', ...
                'Color',ink,'FontSize',10,'HorizontalAlignment','right', ...
                'VerticalAlignment','bottom');
        end
    end

    function renderFrame()
        if ~isvalid(fig), return; end
        if frameNow <= boundaries(2)
            phase = 1;
        elseif frameNow <= boundaries(3)
            phase = 2;
        else
            phase = 3;
        end
        f = min(1,max(0,(frameNow-boundaries(phase))/frames(phase)));
        path = paths{phase};
        rNow = interp1(path.u,path.r,f,'linear');
        angle = interp1(path.u,path.phi,f,'linear');
        [xFull,yFull] = mapRadius(rNow,angle,horizon);
        for part = 1:3
            if part < phase
                set(fullTrails(part),'XData',paths{part}.fullX,'YData',paths{part}.fullY);
            elseif part == phase
                ids = path.u < f;
                set(fullTrails(part),'XData',[path.fullX(ids);xFull], ...
                    'YData',[path.fullY(ids);yFull]);
            else
                set(fullTrails(part),'XData',nan,'YData',nan);
            end
        end
        x = rNow*cos(angle); y = rNow*sin(angle);
        ids = path.u < f;
        set(activeTrail,'XData',[path.r(ids).*cos(path.phi(ids));x], ...
            'YData',[path.r(ids).*sin(path.phi(ids));y],'Color',phaseColors{phase});
        set(shipFull,'XData',xFull,'YData',yFull);
        set(shipPhase,'XData',x,'YData',y);
        % Auto-zoom keeps the active ship visible and opens the near-hole detail.
        lim = max(1.35*max(m.rc,cfg.geom.isco),1.12*rNow);
        xlim(axPhase,[-lim lim]); ylim(axPhase,[-lim lim]);
        if phase ~= lastPhase
            title(axPhase,[phaseNames{phase} ' · auto zoom'],'Color',ink,'FontSize',12);
            lastPhase = phase;
        end
        if phase == 2
            phaseNote.Text = {phaseNotes{phase}; ...
                sprintf('%.6g actual turns → %.2f displayed turns.',m.circleRevs,displayCircleAngle/(2*pi)); ...
                'Linear coordinates; all residence time is retained.'};
        else
            phaseNote.Text = {phaseNotes{phase}; ...
                'Only this phase is shown. Linear scale changes to follow the ship.'; ...
                sprintf('Current radius: %.7g r_g',rNow)};
        end
        daysNow = interp1(path.clockU,path.days,f,'linear');
        yearsNow = interp1(path.clockU,path.years,f,'linear');
        historyIds = m.shipDays < daysNow;
        daysHistory = [m.shipDays(historyIds);daysNow];
        yearsHistory = [m.stationYearsVec(historyIds);yearsNow];
        set(stationClock,'XData',daysHistory,'YData',yearsHistory);
        set(shipClock,'XData',daysHistory,'YData',daysHistory/365.25);
        set(timeMarker,'XData',daysNow,'YData',yearsNow);
        shipText.Text = sprintf('%.6g',daysNow);
        stationText.Text = sprintf('%.7g',yearsNow);
        gainText.Text = sprintf('%.7g',yearsNow-daysNow/365.25);
        % Frame zero is before B1. B2/B3 occur at phase boundaries; B4
        % occurs on docking. Derive from position so seeking never double-counts.
        burnCount = double(frameNow>0) + sum(frameNow>=boundaries(2:4));
        fuelText.Text = groupedNumber(fuelAfterBurn(burnCount+1));
        costText.Text = groupedNumber(costAfterBurn(burnCount+1));
        burnStatus.Text = sprintf('BURNS COMPLETED · %d / 4',burnCount);
        phaseLabel.Text = [phaseNames{phase} '  /  ' phaseNotes{phase}];
        phaseLabel.FontColor = phaseColors{phase};
        progress.Value = frameNow;
        progressText.Text = sprintf('%.0f%%',100*frameNow/totalFrames);
        setappdata(fig,'CurrentPhase',phase);
        setappdata(fig,'CurrentPhysicalRadius',rNow);
        if frameNow >= totalFrames
            phaseLabel.Text = 'MISSION COMPLETE / Station docking';
            phaseLabel.FontColor = green;
            playBtn.Text = 'Replay';
        end
        drawnow limitrate;
    end

    function advance(~,~)
        if ~isvalid(fig), disposeTimer(); return; end
        frameNow = min(totalFrames,frameNow+speed.Value);
        renderFrame();
        if isvalid(fig) && frameNow >= totalFrames
            playing = false;
            stop(playTimer);
        end
    end

    function togglePlayback(~,~)
        if playing
            stop(playTimer); playing = false; playBtn.Text = 'Resume';
        else
            if frameNow >= totalFrames, frameNow = 0; end
            playing = true; playBtn.Text = 'Pause'; start(playTimer);
        end
    end

    function replay(~,~)
        stop(playTimer);
        frameNow = 0; playing = true;
        renderFrame();
        if ~isvalid(fig), return; end
        playBtn.Text = 'Pause'; start(playTimer);
    end

    function seek(~,event)
        stop(playTimer); playing = false;
        frameNow = event.Value;
        playBtn.Text = 'Resume';
        renderFrame();
    end

    function resizePlayback(~,~)
        % Three aligned views remain legible; smaller windows scroll vertically.
        if fig.Position(3) < 1050
            body.ColumnWidth = {'1x'}; body.RowHeight = {500,500,680};
            fullGrid.Parent.Layout.Row = 1; fullGrid.Parent.Layout.Column = 1;
            autoGrid.Parent.Layout.Row = 2; autoGrid.Parent.Layout.Column = 1;
            clockGrid.Parent.Layout.Row = 3; clockGrid.Parent.Layout.Column = 1;
            root.RowHeight = {64,1708,60,48};
        else
            body.RowHeight = {'1x'};
            fullGrid.Parent.Layout.Row = 1; fullGrid.Parent.Layout.Column = 1;
            autoGrid.Parent.Layout.Row = 1; autoGrid.Parent.Layout.Column = 2;
            clockGrid.Parent.Layout.Row = 1; clockGrid.Parent.Layout.Column = 3;
            body.ColumnWidth = {'1x','1x','1x'};
            if fig.Position(4) < 780
                root.RowHeight = {64,600,60,48};
            else
                root.RowHeight = {64,'1x',60,32};
            end
        end
    end

    function timerError(~,~)
        disposeTimer();
        if isvalid(fig)
            playing = false;
            phaseLabel.Text = 'Playback stopped due to a display error. Close and reopen playback.';
            phaseLabel.FontColor = red;
            playBtn.Enable = 'off'; replayBtn.Enable = 'off'; progress.Enable = 'off';
        end
    end

    function disposeTimer()
        if ~isempty(playTimer) && isvalid(playTimer)
            stop(playTimer); delete(playTimer);
        end
    end

    function stopAndClose(~,~)
        disposeTimer();
        if isvalid(fig), delete(fig); end
    end
end

function path = displayPath(r,phi)
% Interpolate in polar coordinates, retaining original sample-index progress.
% A shared progress parameter makes each trail end exactly at the ship.
r = r(:); phi = phi(:);
n = numel(r);
counts = max(1,ceil(abs(diff(phi))/0.025));
% Do not silently connect undersampled large turns with a straight chord.
if any(counts>50000) || sum(counts)>2e6
    error('kerrPresentation:DisplayResolution', ...
        'This trajectory has too much winding for the playback resolution.');
end
u = zeros(sum(counts)+1,1); rr = u; pp = u;
next = 1;
for i = 1:n-1
    fraction = (0:counts(i)-1)'/counts(i);
    ids = next:next+counts(i)-1;
    u(ids) = (i-1+fraction)/(n-1);
    rr(ids) = r(i)+(r(i+1)-r(i))*fraction;
    pp(ids) = phi(i)+(phi(i+1)-phi(i))*fraction;
    next = next+counts(i);
end
u(end) = 1; rr(end) = r(end); pp(end) = phi(end);
path = struct('u',u,'r',rr,'phi',pp);
end

function [x,y] = mapRadius(r,phi,horizon)
rho = log1p(r/horizon);
x = rho.*cos(phi); y = rho.*sin(phi);
end

function bounds = paddedBounds(x,y)
pad = 0.15*max([max(x)-min(x),max(y)-min(y),1]);
bounds = [min(x)-pad max(x)+pad min(y)-pad max(y)+pad];
end

function grid = viewPanel(parent,column,heights)
panel = uipanel(parent,'BackgroundColor','white','BorderType','none');
panel.Layout.Row = 1; panel.Layout.Column = column;
grid = uigridlayout(panel,[numel(heights) 1],'RowHeight',heights, ...
    'Padding',[14 12 14 12],'RowSpacing',8,'BackgroundColor','white');
end

function label = labelAt(parent,text,row,column,fontSize,color,weight)
label = uilabel(parent,'Text',text,'FontName','Segoe UI', ...
    'FontSize',fontSize,'FontColor',color,'FontWeight',weight);
label.Layout.Row = row; label.Layout.Column = column;
end

function text = groupedNumber(value)
% Whole kg/USD for display, with separators for readable mission totals.
text = regexprep(sprintf('%.0f',value),'\d(?=(\d{3})+$)','$0,');
end

function styleAxes(ax,ink)
ax.Color = 'white'; ax.XColor = ink; ax.YColor = ink;
ax.GridColor = [0.45 0.51 0.58]; ax.GridAlpha = 0.22;
ax.FontName = 'Segoe UI'; ax.FontSize = 11;
ax.Toolbar.Visible = 'off';
grid(ax,'on'); box(ax,'on');
end
