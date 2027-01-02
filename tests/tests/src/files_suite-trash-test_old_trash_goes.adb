with Ada.Calendar;

with Files_Suite.Support.Guards;

separate (Files_Suite.Trash)
   procedure Test_Old_Trash_Goes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Info_Folder : constant String := Join (Join (Join (Root, "xdg"), "Trash"), "info");

      function Trashed (Name : String) return String is
         Place    : Unbounded_String;
         Mutation : Files.File_System.Mutation_Result;
      begin
         Write_Binary_File (Join (Root, Name), "bytes of " & Name);
         Mutation := Files.File_System.Trash.Move_To_Trash (Join (Root, Name), Place);
         Assert (Mutation.Success, "trash " & Name);
         return To_String (Place);
      end Trashed;

      procedure Date (Name, When_It_Was : String) is
      begin
         Write_Binary_File
           (Join (Info_Folder, Name & ".trashinfo"),
            "[Trash Info]" & ASCII.LF & "Path=" & Join (Root, Name) & ASCII.LF & "DeletionDate=" & When_It_Was
            & ASCII.LF);
      end Date;

      function Is_There (Path : String) return Boolean is (Ada.Directories.Exists (Path));
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Join (Root, "xdg"));
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      declare
         Old    : constant String := Trashed ("old");
         Recent : constant String := Trashed ("recent");
         Later  : constant String := Trashed ("later");
         Odd    : constant String := Trashed ("odd");
         Gone   : Files.Types.String_Vectors.Vector;
      begin
         Date ("old", "2020-02-29T23:59:59");
         Date ("later", Ada.Calendar.Year_Number'Image (Ada.Calendar.Year_Number'Last) (2 .. 5) & "-01-01T00:00:00");
         Date ("odd", "2020-13-45T00:00:00");
         Gone := Files.File_System.Trash.Delete_Older_Than (36_500);
         Assert (Gone.Is_Empty and then Is_There (Old), "nothing is older than a century");
         Gone := Files.File_System.Trash.Delete_Older_Than (30);
         Files_Suite.Support.Assert_Equal (Natural (Gone.Length), 1, "one is older than a month");
         Files_Suite.Support.Assert_Equal (To_String (Gone.First_Element), Old, "the old one");
         Assert (not Is_There (Old) and then not Is_There (Join (Info_Folder, "old.trashinfo")),
                 "it is gone, with what was noted of it");
         Assert (Is_There (Recent) and then Is_There (Later) and then Is_There (Odd),
                 "what is new, dated ahead or not dated stays");
      end;
   end Test_Old_Trash_Goes;
