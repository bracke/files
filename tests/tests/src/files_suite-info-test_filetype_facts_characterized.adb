with Files.Item_Lists;
with Files.Model.Info_Pane;
with Files.Rendering.Testing;
with Files.File_Types;
with Files.Grouping;
with Files.Preference_Types;
with Ada.Calendar;
separate (Files_Suite.Info)
   --  What every filetype is labelled with, what extra line it falls back to
   --  and which icon it shows -- recorded from the cascades the one MIME table
   --  in Files.File_Types replaced (the kind label in the snapshot's
   --  Filetype_Detail, the extra-info fallback in Filetype_Extra, the icon in
   --  three cascades of Add_Icon), for every filetype they knew plus a few
   --  they did not. Each is checked in the table and end to end through a
   --  snapshot, so a change to either shows here.
   procedure Test_Filetype_Facts_Characterized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.File_Types.Icon_Kind;

      Docx : constant String := "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
      Xlsx : constant String := "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";

      Model    : Files.Model.Window_Model;
      Snapshot : Files.Rendering.View_Snapshot;

      --  Check one filetype. Label and Extra are catalog keys, "" where the
      --  file's extension names it; Icon is the icon a file of the type shows
      --  when its icon identifier names no bundled icon.
      procedure Check
        (Mime  : String;
         Label : String;
         Extra : String;
         Icon  : Files.File_Types.Icon_Kind)
      is
         Facts : constant Files.File_Types.Filetype_Facts := Files.File_Types.Facts_For (Mime);
         Items : Files.Items.Item_Vectors.Vector;
         Item  : Files.Items.Directory_Item :=
           Files.Item_Lists.Make_Item
             (Parent_Path => Root,
              Name        => "sample.dat",
              Kind        => Files.Types.Regular_File_Item,
              Filetype    => Mime);
      begin
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Label_Key (Facts.Label), Label, "the kind label key of '" & Mime & "'");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Extra_Key (Facts.Extra), Extra, "the extra fallback key of '" & Mime & "'");
         Assert (Facts.Icon = Icon, "the icon of '" & Mime & "'");

         --  Through a snapshot: the words on screen and the icon drawn.
         Item.Filetype := To_Unbounded_String (Mime);
         Item.Icon_Id := To_Unbounded_String ("not-a-bundled-icon");
         Items.Append (Item);
         Files.Model.Initialize (Model, Root, Items, Root);
         Files.Model.Selection.Select_Visible (Model, 1);
         Files.Model.Info_Pane.Toggle_Info_Pane (Model);
         Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
         Files_Suite.Support.Assert_Equal
           (To_String (Snapshot.Items.Element (1).Filetype_Detail),
            (if Label = "" then "DAT" else Files.Localization.Text (Label)),
            "the type column shows the kind of '" & Mime & "'");
         Files_Suite.Support.Assert_Equal
           (To_String (Snapshot.Selected_Info.Element (1).Filetype_Extra),
            (if Extra = "" then Detail_Value ("info.extra.extension", "extension", "dat")
             else Files.Localization.Text (Extra)),
            "the info pane's extra line for '" & Mime & "'");
         Assert (Snapshot.Items.Element (1).Icon = Icon, "the snapshot draws '" & Mime & "' with its icon");
      end Check;
   begin
      Reset_Root;

      --  Every filetype the cascades named.
      Check ("text/plain", "info.kind.text", "info.extra.text", Files.File_Types.Text_Icon);
      Check ("text/markdown", "info.kind.markdown", "info.extra.markdown", Files.File_Types.Markdown_Icon);
      Check ("text/x-ada", "info.kind.source.ada", "", Files.File_Types.Text_Icon);
      Check ("application/json", "info.kind.source.json", "", Files.File_Types.Settings_Icon);
      Check ("application/xml", "info.kind.source.xml", "", Files.File_Types.Settings_Icon);
      Check ("image/png", "info.kind.image.png", "info.extra.image", Files.File_Types.Image_Icon);
      Check ("image/jpeg", "info.kind.image.jpeg", "info.extra.image", Files.File_Types.Image_Icon);
      Check ("application/pdf", "info.kind.document.pdf", "", Files.File_Types.Pdf_Icon);
      Check (Docx, "info.kind.document.word", "", Files.File_Types.Document_Icon);
      Check (Xlsx, "info.kind.document.spreadsheet", "", Files.File_Types.Spreadsheet_Icon);
      Check ("application/zip", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("application/x-tar", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("application/gzip-tar", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("application/gzip", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("audio/mpeg", "info.kind.audio", "", Files.File_Types.Audio_Icon);
      Check ("audio/wav", "info.kind.audio", "", Files.File_Types.Audio_Icon);
      Check ("video/mp4", "info.kind.video", "", Files.File_Types.Video_Icon);
      Check ("application/octet-stream", "", "", Files.File_Types.Unknown_Icon);

      --  Filetypes they did not name: by family, else by extension. An
      --  archive, audio or video file is labelled so whatever its exact
      --  type, as the type bands put it (Files.File_Types.Family_Of).
      Check ("image/gif", "", "info.extra.image", Files.File_Types.Image_Icon);
      Check ("text/csv", "", "", Files.File_Types.Spreadsheet_Icon);
      Check ("video/webm", "info.kind.video", "", Files.File_Types.Video_Icon);
      Check ("application/x-7z-compressed", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("application/x-rar-compressed", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("AUDIO/OGG", "info.kind.audio", "", Files.File_Types.Audio_Icon);
      Check ("text/html", "", "", Files.File_Types.Html_Icon);
      Check ("application/xhtml+xml", "", "", Files.File_Types.Html_Icon);
      Check ("text/css", "", "", Files.File_Types.Css_Icon);
      Check ("text/x-scss", "", "", Files.File_Types.Css_Icon);
      Check ("image/svg+xml", "", "info.extra.image", Files.File_Types.Svg_Icon);
      Check ("text/x-vue", "", "", Files.File_Types.Code_Icon);
      Check ("text/x-python", "", "", Files.File_Types.Code_Icon);
      Check ("application/vnd.debian.binary-package", "", "", Files.File_Types.Package_Icon);
      Check ("message/rfc822", "", "", Files.File_Types.Email_Icon);
      Check ("application/vnd.apple.keynote", "", "", Files.File_Types.Presentation_Icon);
      Check ("application/vnd.ms-powerpoint", "", "", Files.File_Types.Presentation_Icon);
      Check ("text/yaml", "", "", Files.File_Types.Settings_Icon);
      Check ("application/epub+zip", "", "", Files.File_Types.Ebook_Icon);
      Check ("font/woff2", "", "", Files.File_Types.Font_Icon);
      Check ("model/stl", "", "", Files.File_Types.Model_Icon);
      Check ("application/x-gguf", "", "", Files.File_Types.Ai_Model_Icon);
      Check ("application/x-safetensors", "", "", Files.File_Types.Ai_Model_Icon);
      Check ("application/x-onnx", "", "", Files.File_Types.Ai_Model_Icon);
      Check ("application/x-npy", "", "", Files.File_Types.Database_Icon);
      Check ("application/x-iso9660-image", "", "", Files.File_Types.Disk_Image_Icon);
      Check ("application/x-sqlite3", "", "", Files.File_Types.Database_Icon);
      Check ("application/x-pem-file", "", "", Files.File_Types.Certificate_Icon);
      Check ("text/calendar", "", "", Files.File_Types.Calendar_Icon);
      Check ("text/vcard", "", "", Files.File_Types.Contact_Icon);
      Check ("application/x-msdownload", "", "", Files.File_Types.Executable_Icon);
      Check ("application/x-run", "", "", Files.File_Types.Executable_Icon);
      Check ("application/x-desktop", "", "", Files.File_Types.Link_Icon);
      Check ("application/x-mswinurl", "", "", Files.File_Types.Link_Icon);
      Check ("application/x-subrip", "", "", Files.File_Types.Subtitles_Icon);
      Check ("application/x-sharedlib", "", "", Files.File_Types.Library_Icon);
      Check ("application/dxf", "", "", Files.File_Types.Drawing_Icon);
      Check ("application/illustrator", "", "", Files.File_Types.Svg_Icon);
      Check ("application/vnd.visio", "", "", Files.File_Types.Drawing_Icon);
      Check ("application/vnd.ms-publisher", "", "", Files.File_Types.Document_Icon);
      Check ("application/x-vhd", "", "", Files.File_Types.Disk_Image_Icon);
      Check ("application/x-lz4", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("application/x-mpegurl", "", "", Files.File_Types.Audio_Icon);
      Check ("image/wmf", "", "info.extra.image", Files.File_Types.Image_Icon);
      Check ("text/x-vhdl", "", "", Files.File_Types.Code_Icon);
      Check ("application/rtf", "", "", Files.File_Types.Document_Icon);
      Check ("application/java-archive", "info.kind.archive", "", Files.File_Types.Archive_Icon);
      Check ("application/x-custom", "", "", Files.File_Types.Unknown_Icon);
      Check ("IMAGE/PNG", "", "", Files.File_Types.Unknown_Icon);
      Check ("", "", "", Files.File_Types.Unknown_Icon);

      --  The type bands and the kind labels read one family: a file in the
      --  archives, audio or video band is labelled an archive, audio or
      --  video, in any case.
      declare
         type Family_Case is record
            Mime : Unbounded_String;
            Band : Unbounded_String;
         end record;
         Cases : constant array (Positive range <>) of Family_Case :=
           [(To_Unbounded_String ("application/x-7z-compressed"), To_Unbounded_String ("details.group.archives")),
            (To_Unbounded_String ("Application/Zip"), To_Unbounded_String ("details.group.archives")),
            (To_Unbounded_String ("audio/flac"), To_Unbounded_String ("details.group.audio")),
            (To_Unbounded_String ("VIDEO/MP4"), To_Unbounded_String ("details.group.video")),
            (To_Unbounded_String ("application/vnd.oasis.opendocument.text"),
             To_Unbounded_String ("details.group.documents")),
            (To_Unbounded_String ("image/webp"), To_Unbounded_String ("details.group.images")),
            (To_Unbounded_String ("application/vnd.debian.binary-package"),
             To_Unbounded_String ("details.group.other")),
            (To_Unbounded_String ("application/java-archive"), To_Unbounded_String ("details.group.archives")),
            (To_Unbounded_String ("application/rtf"), To_Unbounded_String ("details.group.documents")),
            (To_Unbounded_String ("application/epub+zip"), To_Unbounded_String ("details.group.documents")),
            (To_Unbounded_String ("application/postscript"), To_Unbounded_String ("details.group.documents")),
            (To_Unbounded_String ("application/x-lha"), To_Unbounded_String ("details.group.archives")),
            (To_Unbounded_String ("application/x-custom"), To_Unbounded_String ("details.group.other"))];
      begin
         for Item of Cases loop
            declare
               Mime : constant String := To_String (Item.Mime);
               Band : constant Positive :=
                 Files.Grouping.Band_Of
                   (Files.Preference_Types.Group_By_Type, Files.Types.Regular_File_Item, Mime,
                    False, Ada.Calendar.Clock, False, 0, Files.Preference_Types.No_Label, Ada.Calendar.Clock);
               Label : constant String := Files.File_Types.Label_Key (Files.File_Types.Facts_For (Mime).Label);
            begin
               Files_Suite.Support.Assert_Equal
                 (Files.Grouping.Band_Label_Key (Files.Preference_Types.Group_By_Type, Band), To_String (Item.Band),
                  "the type band of '" & Mime & "'");
               if To_String (Item.Band) = "details.group.archives" then
                  Files_Suite.Support.Assert_Equal (Label, "info.kind.archive", "the archive '" & Mime & "' is one");
               elsif To_String (Item.Band) = "details.group.audio" then
                  Files_Suite.Support.Assert_Equal (Label, "info.kind.audio", "the audio '" & Mime & "' is audio");
               elsif To_String (Item.Band) = "details.group.video" then
                  Files_Suite.Support.Assert_Equal (Label, "info.kind.video", "the video '" & Mime & "' is video");
               end if;
            end;
         end loop;
      end;

      --  An icon identifier naming a bundled icon is that icon, whatever the
      --  kind or filetype; otherwise a folder, link or program shows its kind.
      for Icon in Files.File_Types.Icon_Kind loop
         Assert
           (Files.File_Types.Resolve_Icon
              (Files.Types.Regular_File_Item, "application/octet-stream", Files.File_Types.Icon_Name (Icon)) = Icon,
            "the bundled identifier '" & Files.File_Types.Icon_Name (Icon) & "' is its own icon");
      end loop;
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Directory_Item, "inode/directory", "text")
         = Files.File_Types.Text_Icon,
         "a settings mapping to a bundled icon wins over the kind");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Directory_Item, "inode/directory", "custom")
         = Files.File_Types.Folder_Icon,
         "a folder mapped to no bundled icon shows the folder");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Symlink_Item, "image/png", "custom")
         = Files.File_Types.Link_Icon,
         "a link mapped to no bundled icon shows the link, not its filetype's");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Executable_Item, "text/plain", "Folder")
         = Files.File_Types.Executable_Icon,
         "icon identifiers match exactly, and a program shows the program icon");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Other_Item, "image/png", "custom")
         = Files.File_Types.Image_Icon,
         "any other item shows its filetype's icon");
      --  The two generic icons say only "a file": mapped to one of them (as
      --  a settings file written before these kinds had icons maps them), a
      --  file whose filetype has an icon of its own is drawn with that.
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Regular_File_Item, "application/zip", "unknown")
         = Files.File_Types.Archive_Icon,
         "an archive mapped to the unknown icon is drawn as an archive");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Regular_File_Item, "application/pdf", "text")
         = Files.File_Types.Pdf_Icon,
         "a PDF mapped to the text icon is drawn as a PDF");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Regular_File_Item, "application/zip", "image")
         = Files.File_Types.Image_Icon,
         "a mapping to any other bundled icon still wins");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Regular_File_Item, "image/gif", "unknown")
         = Files.File_Types.Image_Icon,
         "an image the settings do not map is drawn as an image");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Regular_File_Item, "text/markdown", "text")
         = Files.File_Types.Text_Icon,
         "a filetype mapped to the text icon keeps it unless it is one of the new kinds");
      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Regular_File_Item, "application/x-custom", "unknown")
         = Files.File_Types.Unknown_Icon,
         "a filetype with no icon of its own stays unknown");

      --  Common extensions the settings do not list are known all the same,
      --  and the settings still decide where they speak.
      declare
         Empty : Files.File_Types.String_Maps.Map;
         Mine  : Files.File_Types.String_Maps.Map;
      begin
         Mine.Include ("gif", "application/x-mine");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Empty, ".GIF"), "image/gif", "gif is an image unasked");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Empty, "mkv"), "video/x-matroska", "mkv is a film unasked");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Empty, "txt"), "",
            "an extension the settings are seeded with is theirs alone to name");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Mine, "gif"), "application/x-mine",
            "the settings' own mapping wins");
      end;

      Assert
        (Files.File_Types.Resolve_Icon (Files.Types.Unknown_Item, "", "")
         = Files.File_Types.Unknown_Icon,
         "an item nothing is known about shows the unknown icon");

      --  The default settings' mappings, as loaded items carry them.
      declare
         Classes : constant Files.File_Types.Classification :=
           Files.Settings.Classification_Of (Files.Settings.Default_Settings);

         function Loaded (Kind : Files.Types.Item_Kind; Mime : String) return Files.File_Types.Icon_Kind is
           (Files.File_Types.Resolve_Icon (Kind, Mime, Files.File_Types.Icon_Id_For (Classes, Kind, Mime)));
      begin
         Assert (Loaded (Files.Types.Directory_Item, "inode/directory") = Files.File_Types.Folder_Icon,
                 "a loaded folder shows the folder icon");
         Assert (Loaded (Files.Types.Regular_File_Item, "text/x-ada") = Files.File_Types.Ada_Icon,
                 "Ada sources show the Ada icon by default");
         Assert (Loaded (Files.Types.Regular_File_Item, "text/markdown") = Files.File_Types.Text_Icon,
                 "Markdown shows the text icon by default");
         Assert (Loaded (Files.Types.Regular_File_Item, "image/png") = Files.File_Types.Image_Icon,
                 "PNG images show the image icon by default");
         Assert (Loaded (Files.Types.Regular_File_Item, "application/x-custom") = Files.File_Types.Unknown_Icon,
                 "an unmapped filetype shows the unknown icon");
      end;
   end Test_Filetype_Facts_Characterized;
