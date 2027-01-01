with Files.Settings.Testing;
with Files_Suite.Interaction_Support;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  A file whose name has no extension has the filetype its first bytes say
   --  it has, and an OpenDocument file the picture it holds as its thumbnail,
   --  whether its name says what it is or not.
   procedure Test_Types_By_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Item_Kind;
      use type Zlib.Status_Code;

      Sheet_Type : constant String := "application/vnd.oasis.opendocument.spreadsheet";
      --  Red at its left, blue at its right.
      Picture    : constant String :=
        Files_Suite.Support.Images.Minimal_Png_RGB
          (2, 1, ASCII.NUL & Character'Val (255) & ASCII.NUL & ASCII.NUL & ASCII.NUL & ASCII.NUL
                 & Character'Val (255));
      Settings   : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model      : Files.Model.Window_Model;
      Load       : Files.File_System.Directory_Load_Result;

      --  Extensions that say two things.
      Shared_Names : constant array (1 .. 4) of Unbounded_String :=
        [To_Unbounded_String (".pub"), To_Unbounded_String (".pot"), To_Unbounded_String (".dts"),
         To_Unbounded_String (".vhd")];

      --  A spreadsheet as LibreOffice packs one, its picture left out unless
      --  With_Picture.
      procedure Write_Sheet (Name : String; With_Picture : Boolean) is
         Inputs : constant Zlib.Text_Array :=
           [To_Unbounded_String (Join (Root, "parts/mimetype")),
            To_Unbounded_String (Join (Root, "parts/page.png"))];
         Names  : constant Zlib.Text_Array :=
           [To_Unbounded_String ("mimetype"),
            To_Unbounded_String (if With_Picture then "Thumbnails/thumbnail.png" else "content.png")];
         Status : Zlib.Status_Code;
      begin
         Zlib.ZIP_Files (Inputs, Join (Root, Name), Names, Mode => Zlib.Stored, Status => Status);
         Assert (Status = Zlib.Ok, "the document " & Name & " is written");
      end Write_Sheet;

      function Item_Named (Name : String) return Files.Items.Directory_Item is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return Item;
            end if;
         end loop;
         Assert (False, "the listing shows " & Name);
         return (others => <>);
      end Item_Named;

      procedure Assert_Type (Name, Filetype : String) is
      begin
         Files_Suite.Support.Assert_Equal (To_String (Item_Named (Name).Filetype), Filetype, "the type of " & Name);
      end Assert_Type;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "parts"));
      Write_Binary_File (Join (Root, "parts/mimetype"), Sheet_Type);
      Write_Binary_File (Join (Root, "parts/page.png"), Picture);
      Write_Sheet ("flour mixes", With_Picture => True);
      Write_Sheet ("named.ods", With_Picture => True);
      Write_Sheet ("plain.ods", With_Picture => False);
      Write_Binary_File (Join (Root, "paper"), "%PDF-1.4" & ASCII.LF);
      Write_Binary_File (Join (Root, "bundle"), "PK" & Character'Val (3) & Character'Val (4) & "short");
      Write_Binary_File (Join (Root, "blob"), "MZ" & ASCII.NUL & ASCII.NUL & "data");
      Write_Binary_File (Join (Root, "older"), "caf" & Character'Val (16#E9#));
      Write_File (Join (Root, "notes"), "No extension" & ASCII.LF);
      Write_Binary_File (Join (Root, "empty"), "");

      --  Music and film types few files have are known by their names.
      Write_File (Join (Root, "bought.m4p"), "sound");
      Write_File (Join (Root, "old.3g2"), "film");

      --  Endings with two meanings: a text is the one, anything else the other.
      for Name of Shared_Names loop
         Write_File (Join (Root, "text" & To_String (Name)), "ssh-ed25519 AAAA" & ASCII.LF);
         Write_Binary_File
           (Join (Root, "other" & To_String (Name)),
            Character'Val (16#D0#) & Character'Val (16#CF#) & Character'Val (16#11#) & [1 .. 60 => ASCII.NUL]);
      end loop;

      --  Trained models: by name, by content without one, and what else ends
      --  in ".pth" and ".bin".
      Write_Binary_File (Join (Root, "tiny.gguf"), "GGUF" & Character'Val (3) & ASCII.NUL);
      Write_Binary_File (Join (Root, "cached model"), "GGUF" & Character'Val (3) & ASCII.NUL);
      Write_Binary_File (Join (Root, "cached weights"), "@" & [1 .. 7 => ASCII.NUL] & "{""__metadata__"":{}}");
      Write_Binary_File (Join (Root, "whisper.bin"), "lmgg" & ASCII.NUL);
      Write_Binary_File
        (Join (Root, "pytorch_model.bin"),
         "PK" & Character'Val (3) & Character'Val (4) & [1 .. 26 => ASCII.NUL] & "archive/data.pkl");
      Write_Binary_File (Join (Root, "installer.bin"), Character'Val (16#7F#) & "ELF" & ASCII.NUL);
      Write_Binary_File (Join (Root, "net.pth"), Character'Val (16#80#) & Character'Val (2) & ASCII.NUL);
      Write_File (Join (Root, "paths.pth"), "/usr/lib/python" & ASCII.LF);

      --  As files copied from a Windows disk are: all may be run, few can be.
      Write_File (Join (Root, "web page"), ASCII.LF & "<!doctype HTML PUBLIC ""-//W3C//DTD HTML 4.0//EN"">");
      Write_File (Join (Root, "old page"), "<!DOCTYPE html>" & ASCII.LF & "<html></html>");
      Write_File (Join (Root, "letter"), "Dear all" & ASCII.LF);
      Write_File (Join (Root, "script"), "#!/bin/sh" & ASCII.LF);
      Write_File (Join (Root, "lone script"), "#!/bin/sh" & ASCII.LF);
      Write_Binary_File (Join (Root, "linux"), Character'Val (16#7F#) & "ELF" & ASCII.NUL);
      Write_Binary_File
        (Join (Root, "mac"),
         Character'Val (16#CF#) & Character'Val (16#FA#) & Character'Val (16#ED#) & Character'Val (16#FE#));
      GNAT.OS_Lib.Set_Executable (Join (Root, "old page"));
      GNAT.OS_Lib.Set_Executable (Join (Root, "letter"));
      GNAT.OS_Lib.Set_Executable (Join (Root, "script"));
      GNAT.OS_Lib.Set_Executable (Join (Root, "linux"));
      GNAT.OS_Lib.Set_Executable (Join (Root, "mac"));
      --  A name that says what the file is says so of these too.
      Write_Binary_File (Join (Root, "photo.png"), Picture);
      Write_File (Join (Root, "letter.txt"), "Dear all" & ASCII.LF);
      Write_File (Join (Root, "tool.py"), "#!/usr/bin/env python3" & ASCII.LF);
      GNAT.OS_Lib.Set_Executable (Join (Root, "photo.png"));
      GNAT.OS_Lib.Set_Executable (Join (Root, "letter.txt"));
      GNAT.OS_Lib.Set_Executable (Join (Root, "tool.py"));

      --  Both kinds of ".ts".
      Write_File (Join (Root, "module.ts"), "Good = true;" & ASCII.LF);
      Write_File (Join (Root, "setup.exe"), "MZ");
      --  And of ".key".
      Write_File (Join (Root, "server.key"), "-----BEGIN PRIVATE KEY-----" & ASCII.LF);
      Write_Binary_File (Join (Root, "raw.key"), Character'Val (16#30#) & Character'Val (16#82#) & ASCII.NUL & "k");
      Write_Binary_File
        (Join (Root, "talk.key"), "PK" & Character'Val (3) & Character'Val (4) & [1 .. 40 => ASCII.NUL]);
      Write_File (Join (Root, "site.url"), "[InternetShortcut]" & ASCII.LF);
      Write_File (Join (Root, "notes.markdown"), "# Notes" & ASCII.LF);
      declare
         Rest : constant String (1 .. 187) := [others => ASCII.NUL];
      begin
         Write_Binary_File (Join (Root, "film.ts"), "G" & Rest & "G" & Rest & "G" & Rest & "G" & Rest);
      end;

      Load := Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      Assert_Type ("module.ts", "text/x-typescript");
      Assert_Type ("bought.m4p", "audio/mp4");
      Assert_Type ("old.3g2", "video/3gpp2");
      Assert_Type ("text.pub", "application/x-pem-file");
      Assert_Type ("other.pub", "application/vnd.ms-publisher");
      Assert_Type ("text.pot", "text/x-gettext-translation");
      Assert_Type ("other.pot", "application/vnd.ms-powerpoint");
      Assert_Type ("text.dts", "text/x-devicetree");
      Assert_Type ("other.dts", "audio/vnd.dts");
      Assert_Type ("text.vhd", "text/x-vhdl");
      Assert_Type ("other.vhd", "application/x-vhd");
      Assert_Type ("tiny.gguf", "application/x-gguf");
      Assert_Type ("cached model", "application/x-gguf");
      Assert_Type ("cached weights", "application/x-safetensors");
      Assert_Type ("whisper.bin", "application/x-ggml");
      Assert_Type ("pytorch_model.bin", "application/x-pytorch");
      Assert_Type ("installer.bin", "application/x-binary");
      Assert_Type ("net.pth", "application/x-pytorch");
      Assert_Type ("paths.pth", "text/plain");
      --  Windows runs it, by its name.
      Assert_Type
        ("setup.exe",
         (if Hostkit.Host.Current = Hostkit.Host.Windows then "application/x-executable"
          else "application/x-msdownload"));
      Assert_Type ("server.key", "application/x-pem-file");
      Assert_Type ("raw.key", "application/x-pem-file");
      Assert_Type ("talk.key", "application/vnd.apple.keynote");
      Assert_Type ("site.url", "application/x-mswinurl");
      Assert_Type ("notes.markdown", "text/markdown");
      Assert_Type ("film.ts", "video/mp2t");
      Assert_Type ("web page", "text/html");
      Assert_Type ("old page", "text/html");
      Assert_Type ("letter", "text/plain");
      Assert_Type ("lone script", "text/plain");
      Assert (Item_Named ("old page").Kind = Files.Types.Regular_File_Item, "a page that may be run is no program");
      Assert_Type ("photo.png", "image/png");
      Assert_Type ("letter.txt", "text/plain");
      Assert (Item_Named ("photo.png").Kind = Files.Types.Regular_File_Item
              and then Item_Named ("photo.png").Thumbnail_Available, "a photo that may be run shows its picture");
      if Files_Suite.Support.Disk.Honours_Executable_Bit then
         Assert_Type ("tool.py", "application/x-executable");
         Assert (To_String (Item_Named ("old page").Permissions) (3) = 'x', "though its permissions say it may");
         Assert_Type ("script", "application/x-executable");
         Assert_Type ("linux", "application/x-executable");
         Assert_Type ("mac", "application/x-executable");
         Assert (Item_Named ("script").Kind = Files.Types.Executable_Item, "a script is a program");
      end if;
      Assert_Type ("flour mixes", Sheet_Type);
      Assert_Type ("named.ods", Sheet_Type);
      Assert_Type ("paper", "application/pdf");
      Assert_Type ("bundle", "application/zip");
      Assert_Type ("blob", "application/octet-stream");
      Assert_Type ("older", "text/plain");
      Assert_Type ("notes", "text/plain");
      Assert_Type ("empty", "text/plain");

      Assert (Item_Named ("flour mixes").Thumbnail_Available, "a document without an extension shows its picture");
      Assert (Item_Named ("named.ods").Thumbnail_Available, "so does one with it");
      Assert (not Item_Named ("plain.ods").Thumbnail_Available, "one saved without a picture keeps its icon");
      declare
         Pixels : constant Guikit.Shared_Bytes.Bytes := Item_Named ("named.ods").Thumbnail_Pixels;
      begin
         Assert
           (Interfaces."=" (Pixels.Element (1), 255) and then Interfaces."=" (Pixels.Element (2), 0),
            "the thumbnail is the document's picture, red at its left");
      end;

      --  A changed type map leaves what the file itself said.
      Model := Files_Suite.Interaction_Support.Loaded_Model (Root);
      Files.Settings.Testing.Add_Extension_Mapping (Settings, "pdf", "application/x-other");
      Files.Model.Reapply_Listing_Settings (Model, Settings, Reclassify => True);
      Files_Suite.Support.Models.Select_Name (Model, "flour mixes");
      Files_Suite.Support.Assert_Equal
        (To_String (Files.Model.Selection.Selected_Item (Model).Filetype), Sheet_Type,
         "the type stays when the type map changes");
   end Test_Types_By_Content;
