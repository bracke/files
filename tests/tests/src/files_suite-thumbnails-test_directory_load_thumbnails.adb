with Files.File_System.Thumbnails;
with Files_Suite.Listings;
with Files.Settings.Testing;
with Files_Suite.Support.Guards;
separate (Files_Suite.Thumbnails)
   procedure Test_Directory_Load_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load     : Files.File_System.Directory_Load_Result;
      Decoded_Png_Source : constant String := Join (Root, "decoded-picture.png");
      Cache_Home : constant String := Join (Root, "cache-home");
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Reset_Root;
      Files_Suite.Support.Guards.Save (Environment, "XDG_CACHE_HOME");
      Write_Binary_File
        (Decoded_Png_Source,
         Minimal_Png_RGB
           (2,
            2,
            Byte (0) & Byte (255) & Byte (0) & Byte (0) & Byte (0) & Byte (255) & Byte (0) &
            Byte (0) & Byte (0) & Byte (0) & Byte (255) & Byte (255) & Byte (255) & Byte (255)));

      Ada.Environment_Variables.Set ("XDG_CACHE_HOME", Cache_Home);
      Load := Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      declare
         Found_Auto_Thumbnail : Boolean := False;
         Extension_Settings    : Files.Settings.Settings_Model := Settings;
         Extension_Load        : Files.File_System.Directory_Load_Result;
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = "decoded-picture.png" then
               Found_Auto_Thumbnail := True;
               Assert (Item.Thumbnail_Available, "directory loading auto-generates image thumbnails");
               Files_Suite.Support.Assert_Equal
                 (Item.Thumbnail_Width,
                  Files.File_System.Thumbnails.Thumbnail_Size,
                  "auto-generated thumbnail records default width");
               Files_Suite.Support.Assert_Equal
                 (Item.Thumbnail_Height,
                  Files.File_System.Thumbnails.Thumbnail_Size,
                  "auto-generated thumbnail records default height");
               Files_Suite.Support.Assert_Equal
                 (Guikit.Shared_Bytes.Length (Item.Thumbnail_Pixels),
                  Files.File_System.Thumbnails.Thumbnail_Size ** 2 * 4,
                  "auto-generated thumbnail loads renderable pixels");
            end if;
         end loop;

         Assert (Found_Auto_Thumbnail, "auto-thumbnail image item is loaded");

         Files.Settings.Testing.Add_Extension_Mapping (Extension_Settings, "webp", "application/octet-stream");
         Write_File (Join (Root, "extension-only.webp"), "P3 1 1 255 0 0 255" & ASCII.LF);
         Extension_Load := Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Extension_Settings);
         Found_Auto_Thumbnail := False;
         for Item of Extension_Load.Items loop
            if To_String (Item.Name) = "extension-only.webp" then
               Found_Auto_Thumbnail := True;
               Assert
                 (Item.Thumbnail_Available,
                  "directory loading auto-generates thumbnails for image extensions");
               Files_Suite.Support.Assert_Equal
                 (Guikit.Shared_Bytes.Length (Item.Thumbnail_Pixels),
                  Files.File_System.Thumbnails.Thumbnail_Size ** 2 * 4,
                  "image-extension thumbnail loads renderable pixels");
            end if;
         end loop;

         Assert (Found_Auto_Thumbnail, "image-extension thumbnail item is loaded");

         --  SVG is decoded like the raster formats (imagelib draws it), so a
         --  .svg gets a thumbnail and Quick Look's image preview too; and the
         --  gzipped .svgz counts as an image by its name alike.
         Write_File
           (Join (Root, "drawing.svg"),
            "<svg xmlns=""http://www.w3.org/2000/svg"" width=""16"" height=""16"">"
            & "<rect width=""16"" height=""16"" fill=""#3070c0""/></svg>");
         Extension_Load := Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
         Found_Auto_Thumbnail := False;
         for Item of Extension_Load.Items loop
            if To_String (Item.Name) = "drawing.svg" then
               Found_Auto_Thumbnail := True;
               Assert (Item.Thumbnail_Available, "directory loading auto-generates SVG thumbnails");
               Files_Suite.Support.Assert_Equal
                 (Guikit.Shared_Bytes.Length (Item.Thumbnail_Pixels),
                  Files.File_System.Thumbnails.Thumbnail_Size ** 2 * 4,
                  "SVG thumbnail loads renderable pixels");
            end if;
         end loop;
         Assert (Found_Auto_Thumbnail, "SVG item is loaded");
         Assert
           (Files.File_System.Thumbnails.Is_Image_Item (Files.Types.Regular_File_Item, "", "drawing.svgz", "unknown"),
            "a gzipped .svgz is classified as an image");
      end;
   end Test_Directory_Load_Thumbnails;
