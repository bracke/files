with Ada.Directories;
with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Diagnostics;
with Files.IO.Capped_Files;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Files.Text_Basics;
with Files.Types;
with Hostkit.Fs;

package body Files.Session is

   use Ada.Strings.Unbounded;

   --  A session names a few folders, and what was selected in tabs
   --  (Text_Of keeps that within this).
   Max_Session_Bytes : constant := 1024 * 1024;

   LF : constant Character := ASCII.LF;

   function Path_For (Settings_Path : String) return String is
     (if Settings_Path = "" then ""
      else Hostkit.Fs.Join (Files.IO.Fs_Primitives.Parent_Directory (Settings_Path), "session.conf"));

   function Kept (Path : Unbounded_String) return Boolean is
     (Length (Path) > 0
      and then Index (Path, String'(1 => LF)) = 0
      and then Index (Path, String'(1 => ASCII.CR)) = 0);

   function Worth_Restoring (Windows : Window_Vectors.Vector) return Boolean is
     (Natural (Windows.Length) >= 2
      or else (Natural (Windows.Length) = 1 and then Natural (Windows.First_Element.Tabs.Length) >= 2)
      or else (for some Window of Windows => not Window.Pane_Tabs.Is_Empty));

   --  A line Name=path for each of Paths.
   function Path_Lines (Name : String; Paths : Files.Types.String_Vectors.Vector) return Unbounded_String is
      Lines : Unbounded_String;
   begin
      for Path of Paths loop
         if Kept (Path) then
            Append (Lines, Name & '=' & Path & LF);
         end if;
      end loop;
      return Lines;
   end Path_Lines;

   --  What Tab opens again with beside its folder, a line each. Room is the
   --  bytes left for such lines, taken from; what does not fit is left out.
   function Detail_Lines (Tab : Files.Model.Tabs.Kept_Tab; Room : in out Integer) return Unbounded_String is

      --  Extra when there is room for it.
      function Fitting (Extra : Unbounded_String) return Unbounded_String is
      begin
         if Length (Extra) > Room then
            return Null_Unbounded_String;
         end if;
         Room := Room - Length (Extra);
         return Extra;
      end Fitting;

      Scroll   : constant String :=
        (if Tab.Scroll = 0 then "" else "scroll=" & Files.Text_Basics.Natural_Text (Tab.Scroll) & LF);
      History  : constant Unbounded_String :=
        Fitting (Scroll & Path_Lines ("back", Tab.Back) & Path_Lines ("forward", Tab.Forward));
      Selected : constant Unbounded_String :=
        Fitting
          (Path_Lines ("selected", Tab.Selected)
           & (if Kept (Tab.Primary) then "primary=" & Tab.Primary & LF else Null_Unbounded_String));
   begin
      return History & Selected;
   end Detail_Lines;

   --  The lines of one pane's tabs: its shown one, then each tab kept; ""
   --  when none is kept.
   function Tab_Lines
     (Tabs : Files.Model.Tabs.Kept_Vectors.Vector; Active : Positive; Room : in out Integer) return String
   is
      Lines  : Unbounded_String;
      Shown  : Natural := 0;
      Before : Natural := 0;
   begin
      for Index in Tabs.First_Index .. Tabs.Last_Index loop
         if Kept (Tabs (Index).Path) then
            Before := Before + 1;
            if Index = Active then
               Shown := Before;
            end if;
            Append (Lines, "tab=" & Tabs (Index).Path & LF & Detail_Lines (Tabs (Index), Room));
         end if;
      end loop;
      return
        (if Before = 0 then ""
         else "active=" & Files.Text_Basics.Natural_Text (Natural'Max (1, Shown)) & LF & To_String (Lines));
   end Tab_Lines;

   --  The lines of a window's closed tabs.
   function Closed_Lines (Closed : Closed_Vectors.Vector; Room : in out Integer) return Unbounded_String is
      Lines : Unbounded_String;
   begin
      --  The last one closed is opened first: it has the room first.
      for Tab of reverse Closed loop
         if Kept (Tab.Kept.Path) then
            Lines :=
              "closed=" & Files.Text_Basics.Natural_Text (Tab.Place) & ':' & Tab.Kept.Path & LF
              & Detail_Lines (Tab.Kept, Room) & Lines;
         end if;
      end loop;
      return Lines;
   end Closed_Lines;

   function Text_Of (Windows : Window_Vectors.Vector) return String is
      Text   : Unbounded_String;
      Room   : Integer := Max_Session_Bytes;
      Open   : array (1 .. Natural (Windows.Length)) of Unbounded_String;

      --  More than a line naming a tab, or a window's own lines, takes
      --  beside the folder.
      Line_Rest : constant := 64;
   begin
      --  The folders come first in what room there is, then the open tabs.
      for Window of Windows loop
         Room := Room - Line_Rest;
         for Tab of Window.Tabs loop
            Room := Room - Length (Tab.Path) - Line_Rest;
         end loop;
         for Tab of Window.Pane_Tabs loop
            Room := Room - Length (Tab.Path) - Line_Rest;
         end loop;
         for Tab of Window.Closed loop
            Room := Room - Length (Tab.Kept.Path) - Line_Rest;
         end loop;
      end loop;
      for Index in Open'Range loop
         declare
            Window : Saved_Tabs renames Windows (Index);
            Tabs   : constant String := Tab_Lines (Window.Tabs, Window.Active, Room);
            Pane   : constant String := Tab_Lines (Window.Pane_Tabs, Window.Pane_Active, Room);
         begin
            if Tabs /= "" then
               Append (Open (Index), "window" & LF & Tabs);
               if Pane /= "" then
                  Append (Open (Index), "pane" & LF & Pane & (if Window.Pane_Focused then "focus=pane" & LF else ""));
               end if;
            end if;
         end;
      end loop;
      for Index in Open'Range loop
         if Length (Open (Index)) > 0 then
            Append (Text, Open (Index) & Closed_Lines (Windows (Index).Closed, Room));
         end if;
      end loop;
      return To_String (Text);
   end Text_Of;

   function Parse (Text : String) return Window_Vectors.Vector is
      Result  : Window_Vectors.Vector;
      Current : Saved_Tabs;
      Shown   : Natural := 1;
      In_Pane : Boolean := False;
      Pane    : Natural := 1;
      First   : Positive := Text'First;

      --  The tab named last, which the lines after it tell more of.
      type Named_Tab is (None, Of_Window, Of_Pane, Closed);
      Named : Named_Tab := None;

      function Tab_Named (Path : String) return Files.Model.Tabs.Kept_Tab is
        (Path => To_Unbounded_String (Path), others => <>);

      --  A line telling more of the tab named last, when Line is one.
      procedure Read_Detail (Line : String) is
         Equals : constant Natural := Ada.Strings.Fixed.Index (Line, "=");
      begin
         if Named = None or else Equals not in Line'First + 1 .. Line'Last - 1 then
            return;
         end if;
         declare
            Name  : constant String := Line (Line'First .. Equals - 1);
            Value : constant String := Line (Equals + 1 .. Line'Last);

            procedure Tell (Tab : in out Files.Model.Tabs.Kept_Tab) is
            begin
               if Name = "back" then
                  Tab.Back.Append (To_Unbounded_String (Value));
               elsif Name = "forward" then
                  Tab.Forward.Append (To_Unbounded_String (Value));
               elsif Name = "selected" then
                  Tab.Selected.Append (To_Unbounded_String (Value));
               elsif Name = "primary" then
                  Tab.Primary := To_Unbounded_String (Value);
               elsif Name = "scroll" then
                  Tab.Scroll := Natural'Value (Value);
               end if;
            end Tell;
         begin
            case Named is
               when None      => null;
               when Of_Window => Tell (Current.Tabs (Current.Tabs.Last_Index));
               when Of_Pane   => Tell (Current.Pane_Tabs (Current.Pane_Tabs.Last_Index));
               when Closed    => Tell (Current.Closed (Current.Closed.Last_Index).Kept);
            end case;
         end;
      exception
         when Constraint_Error =>
            --  Not a number: opened at its top.
            null;
      end Read_Detail;

      --  The window read so far, when it named a tab.
      procedure Finish is
      begin
         if not Current.Tabs.Is_Empty then
            Current.Active := (if Shown in 1 .. Natural (Current.Tabs.Length) then Shown else 1);
            Current.Pane_Active := (if Pane in 1 .. Natural (Current.Pane_Tabs.Length) then Pane else 1);
            Current.Pane_Focused := Current.Pane_Focused and then not Current.Pane_Tabs.Is_Empty;
            Result.Append (Current);
         end if;
         Current := (others => <>);
         Shown := 1;
         Pane := 1;
         In_Pane := False;
         Named := None;
      end Finish;
   begin
      while First <= Text'Last loop
         declare
            Last : Natural := First;
         begin
            while Last <= Text'Last and then Text (Last) /= LF loop
               Last := Last + 1;
            end loop;
            declare
               --  A line ending in CR LF (a file edited elsewhere) loses its CR.
               Stop : constant Natural :=
                 (if Last - 1 >= First and then Text (Last - 1) = ASCII.CR then Last - 2 else Last - 1);
               Line : constant String := Text (First .. Stop);
            begin
               if Line = "window" then
                  Finish;
               elsif Line = "pane" then
                  In_Pane := True;
               elsif Line = "focus=pane" then
                  Current.Pane_Focused := True;
               elsif Line'Length > 4 and then Line (Line'First .. Line'First + 3) = "tab=" then
                  if In_Pane then
                     Current.Pane_Tabs.Append (Tab_Named (Line (Line'First + 4 .. Line'Last)));
                     Named := Of_Pane;
                  else
                     Current.Tabs.Append (Tab_Named (Line (Line'First + 4 .. Line'Last)));
                     Named := Of_Window;
                  end if;
               elsif Line'Length > 7 and then Line (Line'First .. Line'First + 6) = "closed=" then
                  declare
                     Colon : constant Natural := Ada.Strings.Fixed.Index (Line, ":", Line'First + 7);
                  begin
                     Named := None;
                     if Colon in Line'First + 8 .. Line'Last - 1 then
                        Current.Closed.Append
                          (Closed_Folder'
                             (Place => Positive'Value (Line (Line'First + 7 .. Colon - 1)),
                              Kept  => Tab_Named (Line (Colon + 1 .. Line'Last))));
                        Named := Closed;
                     end if;
                  exception
                     when Constraint_Error =>
                        --  No place: a line written by no files, passed over.
                        null;
                  end;
               elsif Line'Length > 7 and then Line (Line'First .. Line'First + 6) = "active=" then
                  declare
                     Number : Natural;
                  begin
                     Number := Natural'Value (Line (Line'First + 7 .. Line'Last));
                     if In_Pane then
                        Pane := Number;
                     else
                        Shown := Number;
                     end if;
                  exception
                     when Constraint_Error =>
                        --  Not a number: the first tab is shown.
                        null;
                  end;
               else
                  Read_Detail (Line);
               end if;
            end;
            First := Last + 1;
         end;
      end loop;
      Finish;
      return Result;
   end Parse;

   procedure Save (Settings_Path : String; Windows : Window_Vectors.Vector) is
      Target : constant String := Path_For (Settings_Path);
      Text   : constant String := Text_Of (Windows);

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         String'Write (Stream, Text);
      end Write;
   begin
      if Target = "" then
         return;
      end if;
      if not Files.IO.Durable_Writes.Published (Files.IO.Durable_Writes.Write_And_Publish (Target, Write'Access)) then
         Files.Diagnostics.Trace ("Files.Session", "session=not-saved");
      end if;
   exception
      when Failure : others =>
         --  A folder that cannot be written: the tabs are not kept, nothing else is lost.
         Files.Diagnostics.Note (Failure, "Files.Session");
   end Save;

   function Take (Settings_Path : String) return Window_Vectors.Vector is
      Source : constant String := Path_For (Settings_Path);
      Status : Files.IO.Capped_Files.Read_Status;
      Result : Window_Vectors.Vector;
      use type Files.IO.Capped_Files.Read_Status;
      use type Ada.Directories.File_Kind;
   begin
      if Source = "" or else Files.IO.Fs_Primitives.Entry_Is_Absent (Source) then
         return Result;
      end if;
      declare
         Text : constant String :=
           Files.IO.Capped_Files.Read_Capped (Source, Max_Session_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
         Read : constant Window_Vectors.Vector :=
           (if Status = Files.IO.Capped_Files.Read_Complete then Parse (Text) else Window_Vectors.Empty_Vector);
      begin
         --  Taken: a files started while this one runs opens as a plain
         --  start; this one's end writes it again.
         if Files.IO.Fs_Primitives.Kind (Source) = Ada.Directories.Ordinary_File then
            Files.IO.Fs_Primitives.Delete_File (Source);
         end if;
         for Window of Read loop
            declare
               Left : Saved_Tabs;

               --  Those of Tabs whose folder is still there, and where the shown one is among them.
               procedure Keep
                 (Tabs   : Files.Model.Tabs.Kept_Vectors.Vector; Active : Positive;
                  Still  : out Files.Model.Tabs.Kept_Vectors.Vector; Shown : out Positive) is
               begin
                  Still.Clear;
                  Shown := 1;
                  for Index in Tabs.First_Index .. Tabs.Last_Index loop
                     declare
                        Path : constant String := To_String (Tabs (Index).Path);
                     begin
                        if not Files.IO.Fs_Primitives.Entry_Is_Absent (Path)
                          and then Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory
                        then
                           Still.Append (Tabs (Index));
                           if Index = Active then
                              Shown := Natural (Still.Length);
                           end if;
                        end if;
                     end;
                  end loop;
               end Keep;
            begin
               Keep (Window.Tabs, Window.Active, Left.Tabs, Left.Active);
               Keep (Window.Pane_Tabs, Window.Pane_Active, Left.Pane_Tabs, Left.Pane_Active);
               Left.Closed := Window.Closed;
               Left.Pane_Focused := Window.Pane_Focused and then not Left.Pane_Tabs.Is_Empty;
               if not Left.Tabs.Is_Empty then
                  Result.Append (Left);
               end if;
            end;
         end loop;
         return Result;
      end;
   exception
      when Failure : others =>
         --  Unreadable or not removable: files starts as with no session.
         Files.Diagnostics.Note (Failure, "Files.Session");
         return Window_Vectors.Empty_Vector;
   end Take;

end Files.Session;
