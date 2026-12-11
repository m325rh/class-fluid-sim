function [writer, file] = openVideo(name, fps)
%OPENVIDEO  start writing a video file
%   [writer, file] = openVideo("speed", 20)
%   a plain name (or relative path) goes in videoFolder(), which is
%   Downloads/fluid_videos on your laptop; a full path is used as given
%   with no extension: .mp4 on Windows/macOS, .avi (Motion JPEG) on Linux,
%   where MATLAB can't write MP4 (e.g. the Unity cluster)
%   the folder is created if it doesn't exist
    name = string(name);
    [folder, base, ext] = fileparts(name);
    if ext == ""
        if ispc || ismac
            ext = ".mp4";
        else
            ext = ".avi";
        end
    end
    isAbsolute = startsWith(folder, ["/", "\", "~"]) || contains(folder, ":");
    if ~isAbsolute
        folder = fullfile(string(videoFolder()), folder);
    end
    if ~isfolder(folder)
        mkdir(folder);
    end
    file = fullfile(folder, base + ext);
    if ext == ".mp4"
        profile = 'MPEG-4';
    else
        profile = 'Motion JPEG AVI';
    end
    writer = VideoWriter(file, profile);
    writer.FrameRate = fps;
    writer.Quality = 95;
    open(writer);
end
