with Files.IO.Record_Fields;
with Ada.Directories;
with Ada.Streams;
with Ada.Streams.Stream_IO;

with Files.Jobs.Process;
with Files.Model.Jobs;

package body Files.Refresh.Testing is
   use type Ada.Streams.Stream_Element_Offset;
   use type Ada.Streams.Stream_IO.Count;

   function Request_Paths_Are_Valid
     (Root, Previous_Path : String;
      Recent              : Boolean) return Boolean is
     (Request_Paths_Are_Consistent (Root, Previous_Path, Recent));

   function Dropped_Reads return Natural is (Files.Refresh.Dropped_Reads);

   function Failed_Reads return Natural is (Files.Refresh.Failed_Reads);

   function Reads_Started return Natural is (Files.Refresh.Reads_Started);

   function Listings_Installed return Natural is (Files.Refresh.Listings_Installed);

   function Answers_View
     (Model            : Files.Model.Window_Model;
      Settings         : Files.Settings.Settings_Model;
      Root             : String;
      Recent           : Boolean;
      Context_Revision : Natural;
      Read_Settings    : Files.Settings.Settings_Model;
      Searched         : Files.UI_Types.Search_Scope;
      Query            : String) return Boolean renames Files.Refresh.Answers_View;

   procedure Close (File : in out Ada.Streams.Stream_IO.File_Type) is
   begin
      if Ada.Streams.Stream_IO.Is_Open (File) then
         Ada.Streams.Stream_IO.Close (File);
      end if;
   exception
      when others => null;
   end Close;

   procedure Replace_Result_Flags
     (Path     : String;
      Success  : Boolean;
      Reloaded : Boolean)
   is
      File        : Ada.Streams.Stream_IO.File_Type;
      Flags_File  : Ada.Streams.Stream_IO.File_Type;
      Flags_Path  : constant String := Path & ".test-flags";
      Flags_First : Ada.Streams.Stream_IO.Count;
      Flags_Last  : Ada.Streams.Stream_IO.Count;
   begin
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      declare
         Header : constant String :=
           Files.IO.Record_Fields.Input_String
             (Ada.Streams.Stream_IO.Stream (File), 128);
         Original_Success : Boolean;
         Original_Reloaded : Boolean;
         pragma Unreferenced (Header, Original_Success, Original_Reloaded);
      begin
         Flags_First := Ada.Streams.Stream_IO.Index (File);
         Original_Success := Boolean'Input (Ada.Streams.Stream_IO.Stream (File));
         Original_Reloaded := Boolean'Input (Ada.Streams.Stream_IO.Stream (File));
         Flags_Last := Ada.Streams.Stream_IO.Index (File);
      end;
      Ada.Streams.Stream_IO.Close (File);

      Ada.Streams.Stream_IO.Create
        (Flags_File, Ada.Streams.Stream_IO.Out_File, Flags_Path);
      Boolean'Output (Ada.Streams.Stream_IO.Stream (Flags_File), Success);
      Boolean'Output (Ada.Streams.Stream_IO.Stream (Flags_File), Reloaded);
      Ada.Streams.Stream_IO.Close (Flags_File);

      declare
         Size : constant Ada.Streams.Stream_IO.Count :=
           Ada.Streams.Stream_IO.Count (Ada.Directories.Size (Path));
         Flags_Size : constant Ada.Streams.Stream_IO.Count :=
           Ada.Streams.Stream_IO.Count (Ada.Directories.Size (Flags_Path));
         Data : Ada.Streams.Stream_Element_Array
           (1 .. Ada.Streams.Stream_Element_Offset (Size));
         Replacement : Ada.Streams.Stream_Element_Array
           (1 .. Ada.Streams.Stream_Element_Offset (Flags_Size));
         Last : Ada.Streams.Stream_Element_Offset;
         Replacement_Last : Ada.Streams.Stream_Element_Offset;
      begin
         if Flags_Size /= Flags_Last - Flags_First then
            raise Program_Error;
         end if;
         Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
         Ada.Streams.Stream_IO.Read (File, Data, Last);
         Ada.Streams.Stream_IO.Close (File);
         Ada.Streams.Stream_IO.Open
           (Flags_File, Ada.Streams.Stream_IO.In_File, Flags_Path);
         Ada.Streams.Stream_IO.Read
           (Flags_File, Replacement, Replacement_Last);
         Ada.Streams.Stream_IO.Close (Flags_File);
         if Last /= Data'Last or else Replacement_Last /= Replacement'Last then
            raise Program_Error;
         end if;
         for Offset in Replacement'Range loop
            Data
              (Ada.Streams.Stream_Element_Offset (Flags_First) + Offset - 1) :=
                Replacement (Offset);
         end loop;
         Ada.Streams.Stream_IO.Create
           (File, Ada.Streams.Stream_IO.Out_File, Path);
         Ada.Streams.Stream_IO.Write (File, Data);
         Ada.Streams.Stream_IO.Close (File);
      end;
      Ada.Directories.Delete_File (Flags_Path);
   exception
      when others =>
         Close (File);
         Close (Flags_File);
         begin
            if Ada.Directories.Exists (Flags_Path) then
               Ada.Directories.Delete_File (Flags_Path);
            end if;
         exception
            when others => null;
         end;
         raise;
   end Replace_Result_Flags;

   procedure Publish_Batch
     (Model : Files.Model.Window_Model;
      Index : Positive;
      Items : Files.Items.Item_Vectors.Vector) is
   begin
      Files.Refresh.Publish_Batch
        (Files.Jobs.Process.Path (Files.Model.Jobs.Background_Refresh (Model), ""), Index, Items);
   end Publish_Batch;

   function Search_View
     (Root     : String;
      Query    : String;
      Scope    : Files.UI_Types.Tree_Search_Scope;
      Settings : Files.Settings.Settings_Model) return Files.File_System.Search.Folder_Search_Result is
     (Files.Refresh.Search_View (Root, Query, Scope, Settings));

end Files.Refresh.Testing;
