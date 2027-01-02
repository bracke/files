with Files.Commands.Status;
with Files.Documents;
with Files_Suite.Support.Models;
separate (Files_Suite.Operations)
   --  Several selected PDFs become one of all their pages, in the order they
   --  are shown; they stay, and Undo removes what was made. A broken one is
   --  named and nothing is made.
   procedure Test_Join_PDFs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "joined");
      Made     : constant String := Join (Dir, "a (joined).pdf");
      Model    : Files.Model.Window_Model;

      function Join_Selected return Files.Operation_Results.Operation_Status is
      begin
         Files.Model.Selection.Select_All_Visible (Model);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Join_PDFs_Command, Model), "they can be joined");
         return Status : constant Files.Operation_Results.Operation_Status :=
           Complete_Operation
             (Model, Settings,
              Files.Controller.Execute_Non_Settings_Command
                (Files.Commands.Join_PDFs_Command, Model, Settings).Operation).Status
         do
            Await_View (Model, Settings);
         end return;
      end Join_Selected;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Write_Binary_File (Join (Dir, "a.pdf"), PDF_Of (1));
      Write_Binary_File (Join (Dir, "b.pdf"), PDF_Of (2));
      Write_Binary_File (Join (Dir, "c.pdf"), PDF_Of (3));
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "a.pdf");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Join_PDFs_Command, Model), "one alone cannot");
      Assert (Join_Selected = Files.Operation_Results.Operation_Success, "the three are joined");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "with nothing to say");
      Files_Suite.Support.Assert_Equal (Files.Documents.Read_Text (Made, 1).Page_Count, 6, "all pages are in it");
      Assert (Ada.Directories.Exists (Join (Dir, "b.pdf")), "the others stay");
      Assert
        (Complete_Operation (Model, Settings, Files_Suite.Operation_Commands.Undo_Last (Model, Settings)).Status
         = Files.Operation_Results.Operation_Success, "it is undone");
      Await_View (Model, Settings);
      Assert (not Ada.Directories.Exists (Made), "and gone");

      Write_Binary_File (Join (Dir, "b.pdf"), "%PDF-1.4 no more than this");
      Assert (Join_Selected = Files.Operation_Results.Operation_Failed, "a broken one refuses");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "error.join.unreadable", "and is named");
      Assert (not Ada.Directories.Exists (Made), "nothing is made");
   end Test_Join_PDFs;
