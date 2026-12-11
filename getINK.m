function C=getINK(INK, x, y)
%Get ink colour at an exact point, bilinear interpolation
    
  % clamp to walls
  x=min(max(x,0), size(INK,1)-1);
  y=min(max(y,0), size(INK,2)-1);


  C=zeros([size(x) size(INK,3)]);
  for c=1:size(INK,3)
      C(:,:,c)=interp2(INK(:,:,c), y+1, x+1);
  end
end