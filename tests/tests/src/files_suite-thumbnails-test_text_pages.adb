with Guikit.Fonts;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  The background listing gives a text file, and a Makefile, a page of
   --  its first lines as its thumbnail; a file named .txt that holds binary
   --  bytes keeps its icon, without the stand-in an undecodable image gets.
   procedure Test_Text_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;

      function Has_Thumbnail (Load : Files.File_System.Directory_Load_Result; Name : String) return Boolean is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return Item.Thumbnail_Available;
            end if;
         end loop;
         return False;
      end Has_Thumbnail;

      --  Whether Name's page has a pixel that is no shade of grey.
      function Is_Coloured (Load : Files.File_System.Directory_Load_Result; Name : String) return Boolean is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               for Pixel in 0 .. Guikit.Shared_Bytes.Length (Item.Thumbnail_Pixels) / 4 - 1 loop
                  declare
                     Red   : constant Interfaces.Unsigned_8 :=
                       Guikit.Shared_Bytes.Element (Item.Thumbnail_Pixels, Pixel * 4 + 1);
                     Blue  : constant Interfaces.Unsigned_8 :=
                       Guikit.Shared_Bytes.Element (Item.Thumbnail_Pixels, Pixel * 4 + 3);
                  begin
                     if Interfaces.Unsigned_8'Max (Red, Blue) - Interfaces.Unsigned_8'Min (Red, Blue) > 40 then
                        return True;
                     end if;
                  end;
               end loop;
            end if;
         end loop;
         return False;
      end Is_Coloured;
   begin
      Reset_Root;
      Write_File (Join (Root, "notes.txt"), "First line" & ASCII.LF & ASCII.HT & "indented" & ASCII.LF);
      Write_File (Join (Root, "Makefile"), "all:" & ASCII.LF & ASCII.HT & "build" & ASCII.LF);
      Write_File (Join (Root, "notes"), "No extension" & ASCII.LF);
      Write_File (Join (Root, "blob"), "MZ" & ASCII.NUL & ASCII.NUL & "data");
      --  Older encodings: Windows-1252, and UTF-16 behind its mark.
      Write_Binary_File
        (Join (Root, "older.txt"),
         "K" & Character'Val (16#E6#) & "re" & ASCII.CR & ASCII.LF & "caf" & Character'Val (16#E9#));
      Write_Binary_File
        (Join (Root, "wide.txt"),
         Character'Val (16#FF#) & Character'Val (16#FE#) & "H" & ASCII.NUL & "i" & ASCII.NUL);
      Write_File (Join (Root, "code.adb"), "procedure Code is null;" & ASCII.LF);
      Write_File (Join (Root, "binary.txt"), "MZ" & ASCII.NUL & ASCII.NUL & "data");
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      begin
         Assert (not Has_Thumbnail (Load, "binary.txt"), "a binary file named .txt keeps its icon");
         Assert (not Has_Thumbnail (Load, "blob"), "so does a binary file without an extension");
         --  A page needs a font to draw with; a host without one shows icons.
         if Guikit.Fonts.Default_Font_Path /= "" then
            Assert (Has_Thumbnail (Load, "notes.txt"), "a text file gets a page of its first lines");
            Assert (Has_Thumbnail (Load, "notes"), "so does a file without an extension");
            Assert (Has_Thumbnail (Load, "older.txt"), "so does a text in Windows-1252");
            Assert (Has_Thumbnail (Load, "wide.txt"), "and one in UTF-16");
            Assert (Has_Thumbnail (Load, "Makefile"), "so does a Makefile, by its name");
            for Item of Load.Items loop
               if To_String (Item.Name) = "notes.txt" then
                  --  Drawn larger, kept at the size every thumbnail has.
                  Files_Suite.Support.Assert_Equal
                    (Item.Thumbnail_Height, Files.File_System.Thumbnails.Thumbnail_Size, "a page is kept as high");
                  Files_Suite.Support.Assert_Equal
                    (Item.Thumbnail_Width, Files.File_System.Thumbnails.Thumbnail_Size * 3 / 4, "and as wide");
               end if;
            end loop;
            Assert (Is_Coloured (Load, "code.adb"), "source code's page is coloured");
            Assert (not Is_Coloured (Load, "notes.txt"), "plain text's is not");
         end if;
      end;
   end Test_Text_Pages;
