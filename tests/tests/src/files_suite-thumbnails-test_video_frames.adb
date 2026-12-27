with Ada.Streams.Stream_IO;
with Files.File_System.Thumbnails;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  The background listing gives a video a frame a tenth of the way in as
   --  its thumbnail (videolib), or its first frame when its length is
   --  unknown; a video in a codec videolib does not decode and a false .mkv
   --  keep their icon, and are not drawn as text pages either.
   procedure Test_Video_Frames (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      LF       : constant String := [ASCII.LF];
      Side     : constant := 16;
      Frames   : constant := 20;

      Black : constant Character := Character'Val (0);
      White : constant Character := Character'Val (255);

      function Has_Thumbnail (Load : Files.File_System.Directory_Load_Result; Name : String) return Boolean is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return Item.Thumbnail_Available;
            end if;
         end loop;
         return False;
      end Has_Thumbnail;

      --  Little-endian numbers and RIFF chunks.
      function U16 (Value : Natural) return String is
        [Character'Val (Value mod 256), Character'Val (Value / 256 mod 256)];
      function U32 (Value : Natural) return String is (U16 (Value mod 65_536) & U16 (Value / 65_536));
      function Chunk (Id, Data : String) return String is (Id & U32 (Data'Length) & Data);
      function List (Id, Data : String) return String is (Chunk ("LIST", Id & Data));

      --  A 25 fps AVI of 24-bit frames (or of a codec named by Codec): the
      --  first black, the others white.
      function Avi (Codec : String := U32 (0)) return String is
         Bytes  : constant := Side * Side * 3;
         Main   : constant String :=
           U32 (40_000) & U32 (0) & U32 (0) & U32 (0) & U32 (Frames) & U32 (0) & U32 (1) & U32 (Bytes)
           & U32 (Side) & U32 (Side) & U32 (0) & U32 (0) & U32 (0) & U32 (0);
         Header : constant String :=
           "vids" & Codec & U32 (0) & U32 (0) & U32 (0) & U32 (1) & U32 (25) & U32 (0) & U32 (Frames)
           & U32 (Bytes) & U32 (0) & U32 (0) & U16 (0) & U16 (0) & U16 (Side) & U16 (Side);
         Format : constant String :=
           U32 (40) & U32 (Side) & U32 (Side) & U16 (1) & U16 (24) & Codec & U32 (Bytes)
           & U32 (0) & U32 (0) & U32 (0) & U32 (0);
         Movie  : Ada.Strings.Unbounded.Unbounded_String;
      begin
         for Index in 1 .. Frames loop
            Append (Movie, Chunk ("00db", String'(1 .. Bytes => (if Index = 1 then Black else White))));
         end loop;
         return Chunk
           ("RIFF",
            "AVI " & List ("hdrl", Chunk ("avih", Main)
                                   & List ("strl", Chunk ("strh", Header) & Chunk ("strf", Format)))
            & List ("movi", To_String (Movie)));
      end Avi;

      --  A YUV4MPEG2 stream, which records no length: a black frame, a white one.
      function Y4m return String is
         Luma   : constant := Side * Side;
         Chroma : constant String (1 .. Luma / 2) := [others => Character'Val (128)];
      begin
         return "YUV4MPEG2 W16 H16 F25:1 Ip A1:1 C420jpeg" & LF
           & "FRAME" & LF & String'(1 .. Luma => Black) & Chroma
           & "FRAME" & LF & String'(1 .. Luma => White) & Chroma;
      end Y4m;

      --  The first pixel's red value in a P6 thumbnail's middle.
      function Middle_Red (Path : String) return Natural is
         use Ada.Streams.Stream_IO;
         File  : File_Type;
         Value : Character;
      begin
         Open (File, In_File, Path);
         --  Half way through the file is well inside the pixels.
         Set_Index (File, Size (File) / 2);
         Character'Read (Stream (File), Value);
         Close (File);
         return Character'Pos (Value);
      end Middle_Red;

      function Made (Name : String) return Files.File_System.Thumbnails.Thumbnail_Result is
        (Files.File_System.Thumbnails.Generate_Thumbnail (Join (Root, Name), Join (Root, "made")));
   begin
      Reset_Root;
      Write_Binary_File (Join (Root, "film.avi"), Avi);
      Write_Binary_File (Join (Root, "stream.y4m"), Y4m);
      Write_Binary_File (Join (Root, "other-codec.avi"), Avi (Codec => "H264"));
      Write_File (Join (Root, "fake.mkv"), "not a film at all" & LF);
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      begin
         Assert (Has_Thumbnail (Load, "film.avi"), "a video gets one of its frames as its thumbnail");
         Assert (Has_Thumbnail (Load, "stream.y4m"), "so does a video of unknown length");
         Assert (not Has_Thumbnail (Load, "other-codec.avi"), "a video videolib does not decode keeps its icon");
         Assert (not Has_Thumbnail (Load, "fake.mkv"), "a file named .mkv that is no video keeps its icon");
      end;
      Assert (Middle_Red (To_String (Made ("film.avi").Thumbnail_Path)) > 200,
              "the frame is a tenth of the way in, not the black first one");
      Assert (Middle_Red (To_String (Made ("stream.y4m").Thumbnail_Path)) < 50,
              "without a length it is the first frame");
      Assert (Files.File_System.Thumbnails.Is_Video_Item (Files.Types.Regular_File_Item, "Film.MKV")
              and then not Files.File_System.Thumbnails.Is_Video_Item (Files.Types.Regular_File_Item, "moving.gif")
              and then not Files.File_System.Thumbnails.Is_Video_Item (Files.Types.Regular_File_Item, "code.ts")
              and then not Files.File_System.Thumbnails.Is_Video_Item (Files.Types.Directory_Item, "folder.mkv"),
              "a video is a regular file named as one; a GIF is an image");
   end Test_Video_Frames;
