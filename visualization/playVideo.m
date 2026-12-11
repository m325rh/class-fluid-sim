function playVideo(file, player)
%PLAYVIDEO  open a finished video in a separate player window
%   playVideo(file)            your computer's default player (QuickTime on a Mac)
%   playVideo(file, "matlab")  MATLAB's own player (implay, Image Processing Toolbox)
%   playVideo(file, "none")    don't open it (e.g. on a cluster with no screen)
    arguments
        file
        player {mustBeMember(player, ["system", "matlab", "none"])} = "system"
    end
    file = char(file);
    switch player
        case "none"
            return
        case "matlab"
            implay(file);
        case "system"
            if ismac
                status = system(sprintf('open "%s"', file));
            elseif ispc
                winopen(file);
                status = 0;
            else
                status = system(sprintf('xdg-open "%s" >/dev/null 2>&1 &', file));
            end
            if status ~= 0
                warning('Could not open %s automatically. Open it by hand, or use Player="matlab".', file);
            end
    end
end
