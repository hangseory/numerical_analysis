function orbit = kerrCircular(r,a)
    % KERRCIRCULAR  Prograde circular geodesic in the equatorial Kerr plane.
    %
    % r: orbital radius in GM/c^2; a: dimensionless spin
    % E and L: conserved specific orbital energy and angular momentum
    % D = dt/dtau: time-dilation factor relative to the distant coordinate time
    % Omega = dphi/dt: orbital angular velocity
    %
    % A *stable* orbit additionally needs r > ISCO; checked by kerrMission.
    % Near r=1, a=1, the original expressions subtract nearly equal terms.
    % Set x=sqrt(r), d=x-1 and spinGap=1-a; rationalize d to avoid
    % subtracting 1 from the rounded square root.
    x = sqrt(r);
    d = (r-1)/(x+1);
    spinGap = 1-a;

    % q = x^3-3*x+2*a = d^2*(d+3)-2*spinGap.
    % This reduces cancellation but q near zero is still sensitive.
    q = d^2*(d+3) - 2*spinGap;
    if q <= 0
        error('No timelike circular geodesic at this radius.');
    end
    % Common denominator: sqrt(r^3-3*r^2+2*a*r^(3/2))
    % equals r^(3/4)*sqrt(q) for positive r.
    denom = r^(3/4)*sqrt(q);
    orbit.Omega = 1/(r*x+a);
    orbit.D = (r*x+a)/denom;
    orbit.ut = orbit.D;
    orbit.uphi = orbit.Omega*orbit.D;
    % Original numerators: E: x^3-2*x+a; L: x^4-2*a*x+a^2.
    % Expand in d and spinGap to reduce near-extremal cancellation.
    orbit.E = (d*(1+3*d+d^2)-spinGap)/denom;
    orbit.L = (d*(2+6*d+4*d^2+d^3) ...
               +2*spinGap*d+spinGap^2)/denom;
end
