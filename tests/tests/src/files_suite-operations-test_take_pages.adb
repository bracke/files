with Files.Commands.Status;
with Files.Documents;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files.Prompts;
with Files_Suite.Support.Models;
separate (Files_Suite.Operations)
   --  The pages typed of the selected PDF become a new one, in the order typed
   --  and each once; every page, or every part, becomes one in a new folder.
   --  Undo removes what was made, a page there is none of is refused, and the
   --  PDF stays.
   procedure Test_Take_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Prompts.Page_Choice_Kind;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "pages");
      Split    : constant String := Join (Dir, "a (pages)");
      Model    : Files.Model.Window_Model;

      --  Ask for the command, type Query, choose the row Down further on.
      procedure Take (Query : String; Expected : Files.Operation_Results.Operation_Status; Down : Natural := 0;
                      Name : String := "a.pdf") is
      begin
         Select_Name (Model, Name);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Take_Pages_Command, Model), "pages can be taken");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Take_Pages_Command, Model);
         Files.Model.Command_Palette.Set_Query (Model, Query);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         for Step in 1 .. Down loop
            declare
               Unused : constant Files.Controller.Controller_Result :=
                 Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
            begin
               null;
            end;
         end loop;
         Assert
           (Complete_Operation
              (Model, Settings,
               Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation).Status
            = Expected,
            """" & Query & """ ends as expected, not with " & Files.Model.Last_Error_Key (Model));
         Await_View (Model, Settings);
      end Take;

      procedure Expect_Pages (Path : String; Count : Natural; What : String) is
      begin
         Assert (Ada.Directories.Exists (Path), What & ": " & Path & " is made");
         Files_Suite.Support.Assert_Equal (Files.Documents.Read_Text (Path, 1).Page_Count, Count, What);
      end Expect_Pages;

      --  Where a page of that width is written in a document.
      function Place_Of (Path : String; Width : Positive) return Natural is
        (Ada.Strings.Fixed.Index (Project_Tools.Files.Read_Raw_File (Path), " " & Plain (Width) & " "));

      function Kind_Of (Text : String) return Files.Prompts.Page_Choice_Kind is (Files.Prompts.Typed_Pages (Text).Kind);
   begin
      Assert (Kind_Of ("1-3, 5") = Files.Prompts.One_Document, "ranges and pages are one document");
      Assert (Kind_Of (" 7- ") = Files.Prompts.One_Document, "an open range is one");
      Assert (Kind_Of ("/1,2") = Files.Prompts.Each_Part, "parts are asked for");
      Assert (Kind_Of ("*") = Files.Prompts.Each_Page, "every page is asked for");
      for Text of Files.Types.String_Vectors.Vector'
        ([To_Unbounded_String (""), To_Unbounded_String ("0"), To_Unbounded_String ("3-1"),
          To_Unbounded_String ("1,,2"), To_Unbounded_String ("1,"), To_Unbounded_String ("a"),
          To_Unbounded_String ("-2"), To_Unbounded_String ("1-2-3"), To_Unbounded_String ("/"),
          To_Unbounded_String ("99999999999")])
      loop
         Assert (Kind_Of (To_String (Text)) = Files.Prompts.No_Pages, """" & To_String (Text) & """ names no pages");
      end loop;

      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Write_Binary_File (Join (Dir, "a.pdf"), PDF_Of (12));
      Write_Binary_File (Join (Dir, "b.pdf"), "%PDF-1.4 no more than this");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);

      Take ("5, 1-2, 1", Files.Operation_Results.Operation_Success);
      Expect_Pages (Join (Dir, "a (5, 1-2, 1).pdf"), 3, "each page is taken once");
      Assert (Place_Of (Join (Dir, "a (5, 1-2, 1).pdf"), 205) > 0, "page 5 is in it");
      Assert (Place_Of (Join (Dir, "a (5, 1-2, 1).pdf"), 203) = 0, "page 3 is not");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Name (Model), "a (5, 1-2, 1).pdf", "what was made is selected");
      Assert
        (Complete_Operation (Model, Settings, Files_Suite.Operation_Commands.Undo_Last (Model, Settings)).Status
         = Files.Operation_Results.Operation_Success, "it is undone");
      Await_View (Model, Settings);
      Assert (not Ada.Directories.Exists (Join (Dir, "a (5, 1-2, 1).pdf")), "and gone");

      Take ("10-", Files.Operation_Results.Operation_Success);
      Expect_Pages (Join (Dir, "a (10-12).pdf"), 3, "an open range goes to the end");

      Take ("", Files.Operation_Results.Operation_Success);
      Expect_Pages (Join (Split, "a (01).pdf"), 1, "every page is one");
      Expect_Pages (Join (Split, "a (12).pdf"), 1, "the last too");
      Assert (Place_Of (Join (Split, "a (07).pdf"), 207) > 0, "and each is the one it is named for");
      Assert
        (Complete_Operation (Model, Settings, Files_Suite.Operation_Commands.Undo_Last (Model, Settings)).Status
         = Files.Operation_Results.Operation_Success, "the split is undone");
      Await_View (Model, Settings);
      Assert (not Ada.Directories.Exists (Split), "with its folder");

      Take ("1-4, 5-12", Files.Operation_Results.Operation_Success, Down => 1);
      Expect_Pages (Join (Split, "a (1-4).pdf"), 4, "the first part");
      Expect_Pages (Join (Split, "a (5-12).pdf"), 8, "the second part");

      Take ("11-20, 13", Files.Operation_Results.Operation_Failed);
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "error.pages.none", "there is no page 13");
      Expect_Pages (Join (Dir, "a.pdf"), 12, "the PDF stays");

      Take ("1", Files.Operation_Results.Operation_Failed, Name => "b.pdf");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "error.join.unreadable", "and is named");
      Files.Model.Selection.Select_All_Visible (Model);
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Take_Pages_Command, Model), "several cannot");
   end Test_Take_Pages;
