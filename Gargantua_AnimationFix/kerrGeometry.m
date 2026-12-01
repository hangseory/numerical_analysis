function geometry = kerrGeometry(a)
    % KERRGEOMETRY  Event horizon and prograde ISCO of a Kerr black hole.
    %
    % Input: 0 <= a < 1
    % radii: GM/c^2
    if a < 0 || a >= 1
        error('Spin must satisfy 0 <= a < 1.');
    end
    
    %% 1-a^2 -> (1-a)(1+a)
    oneMinusASquared = (1-a)*(1+a);
    z1 = 1 + oneMinusASquared^(1/3)*((1+a)^(1/3)+(1-a)^(1/3));
    z2 = sqrt(3*a^2+z1^2);
    
    geometry.horizon = 1 + sqrt(oneMinusASquared);
    geometry.isco = 3 + z2 - sqrt((3-z1)*(3+z1+2*z2));
end
