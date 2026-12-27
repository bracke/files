with Imagelib;
with Videolib.Readers;
with Videolib.Rendering;
with Videolib.Thumbnails;

separate (Files.File_System.Thumbnails)
   --  A video's thumbnail: a frame a tenth of the way in, since films often
   --  start black, decoded and fitted to the thumbnail by videolib. The key
   --  frame at or before that point is taken, so one frame is decoded
   --  however far apart key frames are. A video whose length is unknown
   --  shows its first frame; one videolib does not play shows none.
   function Try_Write_Video_Frame
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is
      use type Videolib.Status_Code;

      Request : Videolib.Thumbnails.Thumbnail_Request :=
        (Policy      => Videolib.Thumbnails.At_Fraction,
         Numerator   => 1,
         Denominator => 10,
         Mode        => Videolib.Readers.Previous_Sync,
         Render      => (Videolib.Rendering.Default_Options with delta
                           Mode   => Videolib.Rendering.Fit_Within,
                           Width  => Size,
                           Height => Size),
         others      => <>);
      Image   : Imagelib.Image;
      Report  : Videolib.Thumbnails.Thumbnail_Report;
      Status  : Videolib.Status_Code;
   begin
      Videolib.Thumbnails.Extract_File (Source_Path, Request, Image, Report, Status);
      if Status in Videolib.Timestamp_Unavailable | Videolib.Not_Seekable | Videolib.End_Of_Stream then
         Request.Policy := Videolib.Thumbnails.First_Frame;
         Videolib.Thumbnails.Extract_File (Source_Path, Request, Image, Report, Status);
      end if;
      if Status /= Videolib.Ok
        or else Image.Width = 0
        or else Image.Height = 0
        or else Natural (Image.Pixels.Length) /= Image.Width * Image.Height * 4
      then
         return False;
      end if;
      declare
         Pixels : Files.Types.Byte_Vectors.Vector;
      begin
         Pixels.Reserve_Capacity (Image.Pixels.Length);
         for Value of Image.Pixels loop
            Pixels.Append (Interfaces.Unsigned_8 (Value));
         end loop;
         Write_Pixels_As_Ppm (Target_Path, Size, Pixels, Image.Width, Image.Height);
      end;
      return True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Thumbnails");
         return False;
   end Try_Write_Video_Frame;
