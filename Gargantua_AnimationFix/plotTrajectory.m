function plotTrajectory(ax,m,cfg,viewMode)
% PLOTTRAJECTORY  Draw the calculated Kerr trajectories clearly.
%
% viewMode = 'full': radial-log overview (all computed winding).
% viewMode = 'zoom': true linear close-up near the black hole.
% viewMode = 'linear': true linear full view, for distance reference.
%
% The plotted curves come from the calculated trajectory. For display only,
% additional polar-coordinate interpolation points are inserted so that the
% graph does not falsely draw straight chords through the black hole.

if nargin < 4
    viewMode = 'full';
end
isZoom = strcmpi(viewMode,'zoom');
isCompressed = strcmpi(viewMode,'full');
cla(ax);
hold(ax,'on');

blue   = [0.12 0.40 0.83];
green  = [0.10 0.61 0.42];
orange = [0.90 0.39 0.17];
red    = [0.79 0.13 0.26];
ink    = [0.10 0.14 0.20];
ax.Color = [1 1 1];
ax.XColor = ink; ax.YColor = ink;
ax.GridColor = [0.65 0.69 0.74];
ax.GridAlpha = 0.35;
ax.FontSize = 11;
h = cfg.geom.horizon;
if isCompressed
    displayRadius = @(r) log1p(r/h);
else
    displayRadius = @(r) r;
end

% ---- 1. Trajectory curves ----
idsApp = find(m.phase==1);
idsRet = find(m.phase==3);
[xA,yA] = polarPlotSamples(m.r(idsApp),m.phi(idsApp));
[xR,yR] = polarPlotSamples(m.r(idsRet),m.phi(idsRet));
if isCompressed
    [xA,yA] = radialLogCoordinates(xA,yA,h);
    [xR,yR] = radialLogCoordinates(xR,yR,h);
end

plot(ax,xA,yA,'Color',blue,'LineWidth',1.8,'DisplayName','Approach');
plot(ax,displayRadius(m.rc)*cos(linspace(0,2*pi,1200)), ...
    displayRadius(m.rc)*sin(linspace(0,2*pi,1200)), ...
    'Color',green,'LineWidth',2.8,'DisplayName','Circular orbit');
plot(ax,xR,yR,'Color',orange,'LineWidth',1.8,'DisplayName','Return');

% ---- 2. Event horizon and ISCO ----
theta = linspace(0,2*pi,1000);
if min(m.r) <= h
    warning('Calculated trajectory reaches or crosses the event horizon.');
end
fill(ax,displayRadius(h)*cos(theta),displayRadius(h)*sin(theta),[0.08 0.12 0.19], ...
    'EdgeColor',[0.08 0.12 0.19], 'LineWidth',0.7, ...
    'DisplayName','Event horizon');
plot(ax,displayRadius(cfg.geom.isco)*cos(theta), ...
    displayRadius(cfg.geom.isco)*sin(theta),'--', ...
    'Color',[0.70 0.55 0.30], 'LineWidth',1.1, ...
    'DisplayName','Prograde ISCO');

% ---- 3. Station and burn locations ----
idxIn = find(m.phase==1,1,'last');
idxCircle = find(m.phase==2,1,'last');
if ~isempty(idxIn) && ~isempty(idxCircle)
    b1 = [cfg.rStation,0];
    b2 = [m.x(idxIn),m.y(idxIn)];
    b3 = [m.x(idxCircle),m.y(idxCircle)];
    b4 = [cfg.rStation,0];
    if isCompressed
        [b1(1),b1(2)] = radialLogCoordinates(b1(1),b1(2),h);
        [b2(1),b2(2)] = radialLogCoordinates(b2(1),b2(2),h);
        [b3(1),b3(2)] = radialLogCoordinates(b3(1),b3(2),h);
        [b4(1),b4(2)] = radialLogCoordinates(b4(1),b4(2),h);
    end

    % Actual station marker
    plot(ax,b1(1),b1(2),'p','MarkerSize',12, ...
        'MarkerFaceColor',[0.25 0.67 0.40], ...
        'MarkerEdgeColor',[0.12 0.29 0.18], ...
        'DisplayName','Space station');

    % Burn markers (B1/B4 occur at the station)
    plot(ax,b1(1),b1(2),'s','MarkerSize',7, ...
        'MarkerFaceColor',red,'MarkerEdgeColor',[0.30 0.06 0.09], ...
        'DisplayName','B1 Departure');
    plot(ax,b2(1),b2(2),'o','MarkerSize',8, ...
        'MarkerFaceColor',red,'MarkerEdgeColor',[0.30 0.06 0.09], ...
        'DisplayName','B2 Orbit insertion');
    plot(ax,b3(1),b3(2),'d','MarkerSize',8, ...
        'MarkerFaceColor',red,'MarkerEdgeColor',[0.30 0.06 0.09], ...
        'DisplayName','B3 Orbit exit');
    plot(ax,b4(1),b4(2),'^','MarkerSize',7, ...
        'MarkerFaceColor',red,'MarkerEdgeColor',[0.30 0.06 0.09], ...
        'DisplayName','B4 Docking');

    % Separate label offsets, not marker positions; B1/B4 share one location.
    labelOffset = 0.07*displayRadius(m.rc);
    if ~isZoom
        labelOffset = max(labelOffset,0.025*displayRadius(cfg.rStation));
        text(ax,b1(1),b1(2)+2*labelOffset,'B1 / B4', ...
            'HorizontalAlignment','center','VerticalAlignment','bottom', ...
            'FontSize',10,'FontWeight','bold','Color',red);
    end
    text(ax,b2(1)-labelOffset,b2(2)+labelOffset,'B2', ...
        'HorizontalAlignment','right','VerticalAlignment','bottom', ...
        'FontSize',10,'FontWeight','bold','Color',red);
    text(ax,b3(1)-labelOffset,b3(2)-labelOffset,'B3', ...
        'HorizontalAlignment','right','VerticalAlignment','top', ...
        'FontSize',10,'FontWeight','bold','Color',red);
end

axis(ax,'equal'); grid(ax,'on');
if isCompressed
    xlabel(ax,'X = log(1 + r/r_+) cos(phi)','Interpreter','none','Color',ink);
    ylabel(ax,'Y = log(1 + r/r_+) sin(phi)','Interpreter','none','Color',ink);
else
    xlabel(ax,'x / r_g','Color',ink); ylabel(ax,'y / r_g','Color',ink);
end

if isZoom
    lim = 1.35*max(m.rc,cfg.geom.isco);
    xlim(ax,[-lim lim]);
    ylim(ax,[-lim lim]);
    legend(ax,'off');
    title(ax,'Near-hole detail · true linear scale','Color',ink);
else
    % Fit the actual path extent rather than wasting half the overview.
    referenceR = displayRadius(max(m.rc,cfg.geom.isco));
    allX = [xA(:);xR(:);-referenceR;referenceR;displayRadius(cfg.rStation)];
    allY = [yA(:);yR(:);-referenceR;referenceR;0];
    allX = allX(isfinite(allX)); allY = allY(isfinite(allY));
    padding = 0.12*max([max(allX)-min(allX),max(allY)-min(allY),referenceR]);
    xlim(ax,[min(allX)-padding max(allX)+padding]);
    ylim(ax,[min(allY)-padding max(allY)+padding]);
    if isCompressed
        title(ax,'Full mission · radial-log overview (not to scale)','Color',ink);
    else
        title(ax,'Full mission · true linear scale','Color',ink);
    end
    lgd = legend(ax,'Location','southoutside','NumColumns',4,'FontSize',9);
    lgd.TextColor = ink; lgd.Color = [1 1 1];
    lgd.EdgeColor = [0.65 0.69 0.74];
end
ax.Title.Color = ink;
hold(ax,'off');
end

function [xDisplay,yDisplay] = radialLogCoordinates(x,y,horizon)
% Display-only polar mapping: preserve angle, compress radial distance.
% Do not apply Cartesian log axes: they cannot represent negative x/y.
r = hypot(x,y);
factor = zeros(size(r));
nonzero = r>0;
factor(nonzero) = log1p(r(nonzero)/horizon)./r(nonzero);
factor(~isfinite(r)) = NaN;
xDisplay = x.*factor;
yDisplay = y.*factor;
end

function [x,y] = polarPlotSamples(r,phi)
% POLARPLOTSAMPLES  Insert plotting points between calculated (r,phi)
% samples for a smooth display.

r=r(:); phi=phi(:);
x=[]; y=[];
for i=1:numel(r)-1
    deltaPhi = abs(phi(i+1)-phi(i));
    steps = max(1,ceil(deltaPhi/0.025));
    if steps>50000
        x=[x; NaN]; %#ok<AGROW>
        y=[y; NaN]; %#ok<AGROW>
        continue;
    end
    f=(0:steps-1)'/steps;
    rr=r(i)+(r(i+1)-r(i))*f;
    pp=phi(i)+(phi(i+1)-phi(i))*f;
    x=[x;rr.*cos(pp)]; %#ok<AGROW>
    y=[y;rr.*sin(pp)]; %#ok<AGROW>
end
x=[x;r(end)*cos(phi(end))];
y=[y;r(end)*sin(phi(end))];
end
