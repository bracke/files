with Files.Commands.Status;
with Files.Diffing;
with Files.Extracting.Testing;
with Files.Item_Lists;
with Files.Model.Quick_Look;
with Zlib;

separate (Files_Suite.Commands)
   procedure Test_Extract_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      LF   : constant Character := ASCII.LF;
      --  A sentence as an old program for Windows writes it, and as it reads.
      Old  : constant String :=
        "Gr" & Character'Val (16#F6#) & Character'Val (16#DF#) & "ere " & Character'Val (16#DC#)
        & "bungen f" & Character'Val (16#FC#) & "r die Stra" & Character'Val (16#DF#) & "e";
      Read : constant String :=
        "Gr" & Character'Val (16#C3#) & Character'Val (16#B6#) & Character'Val (16#C3#) & Character'Val (16#9F#)
        & "ere " & Character'Val (16#C3#) & Character'Val (16#9C#) & "bungen f" & Character'Val (16#C3#)
        & Character'Val (16#BC#) & "r die Stra" & Character'Val (16#C3#) & Character'Val (16#9F#) & "e";

      --  As bytes no text is made of stand around it.
      function Buried (Text : String) return String is
         Gap : constant String := Character'Val (1) & ASCII.NUL & Character'Val (16#FF#) & Character'Val (2);
      begin
         return Gap & Gap & Text & Gap & Gap;
      end Buried;

      function Wide (Text : String) return String is
         Result : String (1 .. 2 * Text'Length) := [others => ASCII.NUL];
      begin
         for Index in Text'Range loop
            Result (2 * (Index - Text'First) + 1) := Text (Index);
         end loop;
         return Result;
      end Wide;

      function Packed (Text : String) return String is
         use type Zlib.Status_Code;
         Input  : Zlib.Byte_Array (1 .. Text'Length);
         Status : Zlib.Status_Code;
      begin
         for Index in Input'Range loop
            Input (Index) := Character'Pos (Text (Text'First + Index - 1));
         end loop;
         declare
            Output : constant Zlib.Byte_Array := Zlib.GZip (Input, Status => Status);
            Result : String (1 .. Output'Length);
         begin
            Assert (Status = Zlib.Ok, "a text is compressed");
            for Index in Result'Range loop
               Result (Index) := Character'Val (Output (Output'First + Index - 1));
            end loop;
            return Result;
         end;
      end Packed;

      function Packed (Text : String; Times : Natural) return String is
        (if Times = 0 then Text else Packed (Packed (Text), Times - 1));

      function Source_Of (Name, Filetype : String) return Files.Extracting.Source is
        ((Path => To_Unbounded_String (Join (Root, Name)), Filetype => To_Unbounded_String (Filetype)));

      function Extracted (Work : String) return String is
         use type Files.Diffing.Read_Status;
         Text : Unbounded_String;
      begin
         Assert
           (Files.Diffing.Read (Join (Files.Extracting.Text_Folder (Work), "Extracted text.md"), Text)
            = Files.Diffing.Read_As_Text, "the text is read");
         return To_String (Text);
      end Extracted;

      function Holds (Text, Part : String) return Boolean is (Ada.Strings.Fixed.Index (Text, Part) > 0);
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "folder"));
      Write_Binary_File (Join (Root, "old.tw"), Buried (Old) & "ab" & ASCII.NUL & Wide ("From a wide text"));
      Write_Binary_File (Join (Root, "packed"), Buried (Packed ("outside " & Packed ("the innermost text")) & "xy"));
      --  As deep as it is looked for; each level has buffers of its own.
      Write_Binary_File (Join (Root, "deep"), Packed ("the deepest text" & LF, Times => 8));
      Write_Binary_File (Join (Root, "numbers"), Buried ("ab" & ASCII.NUL & "c1"));

      --  The command: for any file, but not for folders alone.
      declare
         Items : Files.Items.Item_Vectors.Vector;
         Model : Files.Model.Window_Model;
      begin
         Items.Append (Files.Item_Lists.Make_Item (Root, "folder", Files.Types.Directory_Item, "inode/directory"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "old.tw", Files.Types.Regular_File_Item, ""));
         Files.Model.Initialize (Model, Root, Items, Root);
         Assert
           (not Files.Commands.Status.Is_Enabled (Files.Commands.Extract_Text_Command, Model),
            "nothing selected has no text");
         Select_Name (Model, "folder");
         Assert
           (not Files.Commands.Status.Is_Enabled (Files.Commands.Extract_Text_Command, Model),
            "nor has a folder");
         Files.Model.Selection.Select_All_Visible (Model);
         Assert
           (Files.Commands.Status.Is_Enabled (Files.Commands.Extract_Text_Command, Model),
            "a file has, whatever its type");
         Files.Model.Quick_Look.Ask_Text_Window (Model, "work");
         Assert
           (Files.Controller.Take_Extracted_Text (Model) = "work"
            and then Files.Controller.Take_Extracted_Text (Model) = "",
            "the window layer is asked for one window");
      end;

      declare
         Work : constant String :=
           Files.Extracting.Testing.Prepared
             ([Source_Of ("old.tw", "application/x-techwriter"), Source_Of ("packed", ""), Source_Of ("deep", ""),
               Source_Of ("numbers", "text/plain"), Source_Of ("gone", "text/plain")]);
      begin
         Assert (Work /= "" and then Extracted (Work) = "# Extracted text" & LF, "the title is there at once");
         Files.Extracting.Testing.Extract (Work);
         declare
            Text : constant String := Extracted (Work);
         begin
            Assert
              (Holds (Text, "# Extracted text" & LF & LF & "## old.tw (application/x-techwriter)" & LF),
               "a file's header follows an empty line: " & Text);
            Assert (Holds (Text, LF & Read & LF), "an old character set is read: " & Text);
            Assert (Holds (Text, LF & "From a wide text" & LF), "and two bytes a character: " & Text);
            Assert (Holds (Text, LF & LF & "## packed" & LF), "a file of no known type has its name alone: " & Text);
            Assert (Holds (Text, LF & "the innermost text" & LF), "what is compressed twice is read: " & Text);
            Assert (Holds (Text, "the deepest text"), "and what is compressed eight times: " & Text);
            Assert
              (Holds (Text, "## numbers (text/plain)" & LF & "*" & Files.Localization.Text ("extract_text.none")),
               "a file without text says so: " & Text);
            Assert
              (Holds (Text, "## gone (text/plain)" & LF & "*" & Files.Localization.Text ("extract_text.unreadable")),
               "and one that cannot be read: " & Text);
         end;

         --  A work whose text is no more wanted ends, and leaves nothing.
         Files.Extracting.Discard (Work);
         Assert (not Ada.Directories.Exists (Work), "the text goes with its window");
      end;

      --  A long text is shown whole, and stays so as it is read again.
      declare
         --  More than a preview holds, and more than a stack does.
         Many  : constant Positive := 300_000;
         Lines : Unbounded_String;
         Model : Files.Model.Window_Model;
      begin
         for Line in 1 .. Many loop
            Append (Lines, "a line of a long text, number" & Line'Image & LF);
         end loop;
         Ada.Directories.Create_Path (Join (Root, "text"));
         Write_Binary_File (Join (Join (Root, "text"), "long.md"), To_String (Lines));
         Open_Folder (Model, Join (Root, "text"), Files.Settings.Default_Settings);
         Files.Controller.Preview_Extracted_Text (Model);
         Assert
           (Files.Model.Quick_Look.Content_Of (Model).Text_Lines.Length = Many
            and then not Files.Model.Quick_Look.Content_Of (Model).Text_Truncated
            and then To_String (Files.Model.Quick_Look.Content_Of (Model).Text_Lines.Last_Element)
                     = "a line of a long text, number" & Many'Image,
            "every line is there");
      end;
      Reset_Root;
   end Test_Extract_Text;
