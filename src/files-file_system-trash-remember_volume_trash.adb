with Ada.Streams;
with Files.IO.Durable_Writes;

separate (Files.File_System.Trash)
procedure Remember_Volume_Trash (Base : String) is
   List : constant String := Volume_Trash_List_Path;

   --  Replace the list with Known and Base, published whole: written to
   --  a temporary of this process's own (background jobs trash too) and
   --  renamed over the list once its content is on the device, so a
   --  crash leaves the old list or the new one, never an empty one. A
   --  list that will not sync is not published; one published whose
   --  folder will not sync (Published_Not_Durable) is kept.
   procedure Write (Known : Files.Types.String_Vectors.Vector) is
      procedure Lines (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         for Item of Known loop
            --  Bounded: the oldest are dropped first.
            if Natural (Known.Length) < Max_Remembered_Volume_Trashes
              or else Item /= Known.First_Element
            then
               String'Write (Stream, To_String (Item) & ASCII.LF);
            end if;
         end loop;
         String'Write (Stream, Base & ASCII.LF);
      end Lines;

      Temporary : Files.Types.UString;
      Identity  : Files.Types.UString;
   begin
      Files.IO.Fs_Primitives.Create_Path (Support.Files_Data_Directory);
      --  A temporary a crash left before this process started goes first.
      Files.IO.Durable_Writes.Sweep_Stale_Temporaries (List);
      Files.IO.Durable_Writes.Write_Private_Temporary (List, Lines'Access, Temporary, Identity);
      case Files.IO.Durable_Writes.Publish (To_String (Temporary), List) is
         when Files.IO.Durable_Writes.Published_Durable | Files.IO.Durable_Writes.Published_Not_Durable =>
            null;
         when Files.IO.Durable_Writes.Not_Published =>
            Files.IO.Durable_Writes.Remove_Owned (To_String (Temporary), To_String (Identity));
      end case;
   end Write;
begin
   if List = "" then
      return;
   end if;
   --  Another process (a background job) may replace the list between
   --  this one's read and its rename, and one of the two additions is
   --  lost: read it back, and write again while Base is missing.
   for Attempt in 1 .. 3 loop
      declare
         Complete : Boolean;
         Known    : constant Files.Types.String_Vectors.Vector := Remembered_Volume_Trashes (Complete);
      begin
         --  A list that could not be read is left as it is: written from
         --  what was read, it would forget every other volume's trash.
         exit when not Complete or else Known.Contains (To_Unbounded_String (Base));
         Write (Known);
      end;
   end loop;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
end Remember_Volume_Trash;
