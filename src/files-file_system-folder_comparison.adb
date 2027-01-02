with Ada.Calendar;
with Ada.Containers.Ordered_Maps;
with Ada.Directories;
with Ada.Real_Time;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Hostkit.Fs;

package body Files.File_System.Folder_Comparison is
   use Ada.Strings.Unbounded;
   use Files.Folder_Differences;
   use type Ada.Calendar.Time;
   use type Ada.Real_Time.Time;
   use type Ada.Streams.Stream_Element_Array;
   use type Ada.Streams.Stream_Element_Offset;

   Trace_Name : constant String := "Files.File_System.Folder_Comparison";

   --  Times this close are one: FAT notes only every other second.
   Same_Time : constant Duration := 2.0;

   --  How much of two files is held to be compared.
   Chunk_Bytes : constant := 64 * 1024;

   type Entry_Sort is (A_File, A_Folder, A_Link);

   package Name_Maps is new Ada.Containers.Ordered_Maps (Unbounded_String, Entry_Sort);

   function Compared
     (Left  : String;
      Right : String;
      Limit : Duration := 300.0) return Files.Folder_Differences.Comparison
   is
      Until_Time : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (Limit);
      Result     : Comparison := (Read => True, Is_Whole => True, Entries => <>);

      function Is_Late return Boolean is (Ada.Real_Time.Clock >= Until_Time);

      --  What the folder at Path holds.
      function Names_In (Path : String) return Name_Maps.Map is
         Names : Name_Maps.Map;

         procedure Visit (Name : String; Stop : in out Boolean) is
            Full : constant String := Hostkit.Fs.Join (Path, Name);
         begin
            Names.Include
              (To_Unbounded_String (Name),
               (if Hostkit.Fs.Is_Link (Full) then A_Link
                elsif Files.IO.Fs_Primitives.Directory_Exists (Full) then A_Folder
                else A_File));
            Stop := Is_Late;
         end Visit;
      begin
         Files.IO.Fs_Primitives.For_Each_Name (Path, Visit'Access);
         return Names;
      end Names_In;

      procedure Note (Path : String; Kind : Difference) is
      begin
         Result.Entries.Append (Entry_Difference'(To_Unbounded_String (Path), Kind));
      end Note;

      --  Whether two files of one size hold the same bytes; Known is False
      --  when the time was up first.
      function Same_Bytes (One, Other : String; Known : out Boolean) return Boolean is
         package Stream_IO renames Ada.Streams.Stream_IO;
         type Chunk_Access is access Ada.Streams.Stream_Element_Array;
         for Chunk_Access'Storage_Size use 2 * Chunk_Bytes + 128;
         First  : constant Chunk_Access := new Ada.Streams.Stream_Element_Array (1 .. Chunk_Bytes);
         Second : constant Chunk_Access := new Ada.Streams.Stream_Element_Array (1 .. Chunk_Bytes);
         File_1, File_2 : Stream_IO.File_Type;
         Last_1, Last_2 : Ada.Streams.Stream_Element_Offset;
         Same   : Boolean := True;

         procedure Close (File : in out Stream_IO.File_Type) is
         begin
            if Stream_IO.Is_Open (File) then
               Stream_IO.Close (File);
            end if;
         end Close;

         --  Fill Into, short only at the file's end.
         procedure Fill
           (File : Stream_IO.File_Type;
            Into : in out Ada.Streams.Stream_Element_Array;
            Last : out Ada.Streams.Stream_Element_Offset)
         is
            Before : Ada.Streams.Stream_Element_Offset;
         begin
            Last := Into'First - 1;
            loop
               Before := Last;
               Stream_IO.Read (File, Into (Before + 1 .. Into'Last), Last);
               exit when Last = Before or else Last = Into'Last;
            end loop;
         end Fill;
      begin
         Known := True;
         Hostkit.Fs.Open_Stream (File_1, Stream_IO.In_File, One);
         Hostkit.Fs.Open_Stream (File_2, Stream_IO.In_File, Other);
         loop
            Fill (File_1, First.all, Last_1);
            Fill (File_2, Second.all, Last_2);
            Same := Last_1 = Last_2 and then First (1 .. Last_1) = Second (1 .. Last_2);
            exit when not Same or else Last_1 < First'Last;
            if Is_Late then
               Known := False;
               exit;
            end if;
         end loop;
         Close (File_1);
         Close (File_2);
         return Same;
      exception
         when others =>
            Close (File_1);
            Close (File_2);
            raise;
      end Same_Bytes;

      --  Two files of one name.
      procedure Compare_Files (Path, One, Other : String) is
         use type Ada.Directories.File_Size;
         Same_Size : constant Boolean := Hostkit.Fs.Size_Of (One) = Hostkit.Fs.Size_Of (Other);
         Apart     : constant Duration :=
           Hostkit.Fs.Modification_Time_Of (One) - Hostkit.Fs.Modification_Time_Of (Other);
         Known     : Boolean := True;
      begin
         if Same_Size and then (abs Apart < Same_Time or else Same_Bytes (One, Other, Known)) then
            if not Known then
               Result.Is_Whole := False;
               Note (Path, Unclear);
            end if;
         else
            Note
              (Path,
               (if abs Apart < Same_Time then Unclear elsif Apart > 0.0 then Left_Newer else Right_Newer));
         end if;
      end Compare_Files;

      --  Compare the folders at Path below both; "" for the two themselves.
      procedure Compare (Path : String) is
         function Below (Root : String) return String is (if Path = "" then Root else Hostkit.Fs.Join (Root, Path));

         In_Left  : constant Name_Maps.Map := Names_In (Below (Left));
         In_Right : constant Name_Maps.Map := Names_In (Below (Right));

         --  An entry of both folders.
         procedure Compare_Entries (Inner : String; Here, There : Entry_Sort) is
            One   : constant String := Hostkit.Fs.Join (Left, Inner);
            Other : constant String := Hostkit.Fs.Join (Right, Inner);
            Target_1, Target_2 : Unbounded_String;
         begin
            if Here /= There then
               Note (Inner, Unclear);
               return;
            end if;
            case Here is
               when A_Folder =>
                  Compare (Inner);
               when A_File =>
                  Compare_Files (Inner, One, Other);
               when A_Link =>
                  if not Hostkit.Fs.Read_Link_Target (One, Target_1)
                    or else not Hostkit.Fs.Read_Link_Target (Other, Target_2)
                    or else Target_1 /= Target_2
                  then
                     Note (Inner, Unclear);
                  end if;
            end case;
         exception
            when Error : others =>
               --  One that cannot be read does not stop the rest.
               Files.Diagnostics.Note (Error, Trace_Name);
               Note (Inner, Unclear);
         end Compare_Entries;

         --  Every name once, in order.
         Names : Name_Maps.Map := In_Left;
      begin
         for Position in In_Right.Iterate loop
            Names.Include (Name_Maps.Key (Position), Name_Maps.Element (Position));
         end loop;
         for Position in Names.Iterate loop
            if Is_Late then
               Result.Is_Whole := False;
               return;
            end if;
            declare
               Name  : Unbounded_String renames Name_Maps.Key (Position);
               Inner : constant String :=
                 (if Path = "" then To_String (Name) else Hostkit.Fs.Join (Path, To_String (Name)));
            begin
               if not In_Right.Contains (Name) then
                  Note (Inner, Only_Left);
               elsif not In_Left.Contains (Name) then
                  Note (Inner, Only_Right);
               else
                  Compare_Entries (Inner, In_Left (Name), In_Right (Name));
               end if;
            end;
         end loop;
      end Compare;
   begin
      Compare ("");
      return Result;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, Trace_Name);
         return (others => <>);
   end Compared;

end Files.File_System.Folder_Comparison;
