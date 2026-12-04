separate (Files.File_System.Content_Info)
function Image_Dimensions_Info
  (Path     : String;
   Filetype : String)
   return Files.Extra_Info.Info
is
   use type GNAT.OS_Lib.Large_File_Size;
   File   : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
   Buffer : Ada.Streams.Stream_Element_Array (1 .. 32);
   Last   : Ada.Streams.Stream_Element_Offset;
   Width  : Natural;
   Height : Natural;

   --  An image's size as data; nothing when either side is unknown.
   function Dimensions (Across, Down : Natural) return Files.Extra_Info.Info is
     (if Across = 0 or else Down = 0 then Files.Extra_Info.No_Info
      else Files.Extra_Info.Make (Files.Extra_Info.Image_Dimensions, Width => Across, Height => Down));

begin
   if Filetype /= "image/png" and then Filetype /= "image/jpeg" then
      return Files.Extra_Info.No_Info;
   end if;

   File := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
   if File = GNAT.OS_Lib.Invalid_FD then
      return Files.Extra_Info.No_Info;
   end if;
   Read_Descriptor (File, Buffer, Last);

   --  Width and height mean something only in the mandatory first IHDR
   --  chunk; a signature alone is not enough.
   if Filetype = "image/png" and then Files.Images.PNG_Header (Buffer (1 .. Last), Width, Height) then
      Close_Read_Descriptor (File);
      return Dimensions (Width, Height);
   elsif Filetype = "image/jpeg" then
      --  The marker walk reads the file from its start, no further than
      --  the scan bound.
      declare
         File_Length : constant GNAT.OS_Lib.Large_File_Size := GNAT.OS_Lib.File_Length64 (File);
         Scan_End    : constant GNAT.OS_Lib.Large_File_Size :=
           GNAT.OS_Lib.Large_File_Size'Min (File_Length, GNAT.OS_Lib.Large_File_Size (Extra_Scan_Byte_Limit));
         Position    : GNAT.OS_Lib.Large_File_Size := 0;

         function Within (Count : Natural) return Boolean is
           (File_Length >= 0 and then GNAT.OS_Lib.Large_File_Size (Count) <= Scan_End - Position);

         procedure Read
           (Data      : out Ada.Streams.Stream_Element_Array;
            Data_Last : out Ada.Streams.Stream_Element_Offset) is
         begin
            if not Within (Data'Length) then
               Data_Last := Data'First - 1;
               return;
            end if;
            Read_Descriptor (File, Data, Data_Last);
            if Data_Last >= Data'First then
               Position := Position + GNAT.OS_Lib.Large_File_Size (Data_Last - Data'First + 1);
            end if;
         end Read;

         function Skip (Count : Natural) return Boolean is
         begin
            if not Within (Count) then
               return False;
            end if;
            GNAT.OS_Lib.Lseek (File, Long_Integer (Count), GNAT.OS_Lib.Seek_Cur);
            Position := Position + GNAT.OS_Lib.Large_File_Size (Count);
            return True;
         end Skip;

         function Walk is new Files.Images.JPEG_Header (Read, Skip);
         Found : Boolean;
      begin
         GNAT.OS_Lib.Lseek (File, 0, GNAT.OS_Lib.Seek_Set);
         Found := Walk (Width, Height);
         Close_Read_Descriptor (File);
         return (if Found then Dimensions (Width, Height) else Files.Extra_Info.No_Info);
      end;
   end if;

   Close_Read_Descriptor (File);
   return Files.Extra_Info.No_Info;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      Close_Read_Descriptor (File);
      return Files.Extra_Info.No_Info;
end Image_Dimensions_Info;
