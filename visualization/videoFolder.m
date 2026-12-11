function folder = videoFolder()
%VIDEOFOLDER  where videos are saved: Downloads/fluid_videos on your laptop
%   videos are kept out of the OneDrive project folder, so large files stay
%   local and OneDrive can't touch a file while MATLAB is still writing it.
%   on a machine with no Downloads folder (e.g. the Unity cluster) this uses
%   ./videos in the current folder instead. Change the path here if you like.
    if ispc
        home = getenv('USERPROFILE');
    else
        home = getenv('HOME');
    end
    downloads = fullfile(home, 'Downloads');
    if isfolder(downloads)
        folder = fullfile(downloads, 'fluid_videos');
    else
        folder = fullfile(pwd, 'videos');
    end
end
