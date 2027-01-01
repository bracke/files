with Ada.Unchecked_Deallocation;

separate (Files.Images)
procedure File_Extent
  (Path   : String;
   Width  : out Natural;
   Height : out Natural)
is
   use type GNAT.OS_Lib.File_Descriptor;
   type Data_Access is access Ada.Streams.Stream_Element_Array;
   procedure Release is new Ada.Unchecked_Deallocation (Ada.Streams.Stream_Element_Array, Data_Access);

   --  Most formats say their size in the first bytes; a photo's may follow
   --  its thumbnail, and a TIFF's may stand at the end of the file.
   Attempts   : constant array (1 .. 2) of Positive := [262_144, 32 * 1_024 * 1_024];
   Descriptor : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
   Data       : Data_Access;
   Length     : Long_Long_Integer;
   Wanted     : Natural;
   Filled     : Natural;
   Count      : Integer;

   procedure Clean is
   begin
      if Descriptor /= GNAT.OS_Lib.Invalid_FD then
         GNAT.OS_Lib.Close (Descriptor);
         Descriptor := GNAT.OS_Lib.Invalid_FD;
      end if;
      Release (Data);
   end Clean;
begin
   Width := 0;
   Height := 0;
   for Most of Attempts loop
      Descriptor := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
      if Descriptor = GNAT.OS_Lib.Invalid_FD then
         return;
      end if;
      Length := Long_Long_Integer (GNAT.OS_Lib.File_Length64 (Descriptor));
      Wanted := Natural (Long_Long_Integer'Max (0, Long_Long_Integer'Min (Length, Long_Long_Integer (Most))));
      exit when Wanted = 0;
      Data := new Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Wanted));
      Filled := 0;
      while Filled < Wanted loop
         Count := GNAT.OS_Lib.Read
           (Descriptor, Data (Data'First + Ada.Streams.Stream_Element_Offset (Filled))'Address, Wanted - Filled);
         exit when Count <= 0;
         Filled := Filled + Count;
      end loop;
      exit when Filled > 0
        and then Imagelib.Extent (Data (1 .. Ada.Streams.Stream_Element_Offset (Filled)), Width, Height);
      Width := 0;
      Height := 0;
      --  The whole file was read: more of it would not help.
      exit when Long_Long_Integer (Wanted) = Length;
      Clean;
   end loop;
   Clean;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Images");
      Clean;
      Width := 0;
      Height := 0;
end File_Extent;
