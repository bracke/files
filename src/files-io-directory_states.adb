with Ada.Calendar;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Files.Types;
with Hostkit.Fs;
with Hostkit.Metadata;
with Interfaces;

package body Files.IO.Directory_States is

   use Ada.Strings.Unbounded;
   use Files.File_System_Types;
   use type Ada.Calendar.Time;
   use type Ada.Directories.File_Kind;

   procedure For_Each_Entry
     (Path : String; Visit : not null access procedure (Name : String))
   is
      --  Memory is bounded by the name bytes; the entry cap only stops a
      --  pathological directory. At 100_000 an ordinary large folder (a
      --  maildir, a cache, a dataset) could not be opened, copied or deleted.
      Max_Entries : constant Natural := Max_Directory_Entries;
      Max_Name_Bytes : constant Natural := 64 * 1024 * 1024;
      Names : Files.Types.String_Vectors.Vector;
      Name_Bytes : Natural := 0;

      procedure Collect (Name : String; Stop : in out Boolean) is
         pragma Unreferenced (Stop);
      begin
         if Natural (Names.Length) >= Max_Entries or else Name'Length > Max_Name_Bytes - Name_Bytes then
            raise Ada.Directories.Use_Error;
         end if;
         Names.Append (To_Unbounded_String (Name));
         Name_Bytes := Name_Bytes + Name'Length;
      end Collect;
   begin
      Files.IO.Fs_Primitives.For_Each_Name (Path, Collect'Access);
      --  Recursion retains neither a large buffer nor an open directory.
      for Name of Names loop
         Visit (To_String (Name));
      end loop;
   end For_Each_Entry;

   procedure Add_To_Signature
     (Result : in out Directory_Signature;
      Name   : String)
   is
      function Entry_Checksum
        (Name : String;
         Kind : Ada.Directories.File_Kind;
         Size : Long_Long_Integer)
         return Natural
      is
         Value : Natural := Ada.Directories.File_Kind'Pos (Kind) + 1;
      begin
         for Character_Value of Name loop
            Value := Mix_Checksum (Value, Long_Long_Integer (Character'Pos (Character_Value)));
         end loop;

         return Mix_Checksum (Value, Long_Long_Integer'Max (0, Size));
      end Entry_Checksum;

      --  One no-follow stat answers everything a listing shows: both times
      --  (a chmod or chown moves only the change time; cp -p keeps an old
      --  modification time), the size, the mode with the entry's type, and the
      --  owner. Ada.Directories took about three stats per question asked.
      function Revision_Checksum
        (Name     : String;
         Revision : Hostkit.Metadata.Entry_Revision)
         return Natural
      is
         Value : Natural := 7;

         procedure Mix (Field : Interfaces.Unsigned_64) is
            use type Interfaces.Unsigned_64;
         begin
            Value := Mix_Checksum (Value, Long_Long_Integer (Field mod Checksum_Modulus));
         end Mix;
      begin
         for Character_Value of Name loop
            Mix (Interfaces.Unsigned_64 (Character'Pos (Character_Value)));
         end loop;
         Mix (Revision.Modified_Seconds);
         Mix (Revision.Modified_Nanoseconds);
         Mix (Revision.Changed_Seconds);
         Mix (Revision.Changed_Nanoseconds);
         Mix (Revision.Size);
         Mix (Revision.Mode);
         Mix (Revision.User_Id);
         Mix (Revision.Group_Id);
         return Value;
      end Revision_Checksum;

      Revision : constant Hostkit.Metadata.Entry_Revision :=
        Hostkit.Metadata.Entry_Revision_Of (Hostkit.Fs.Join (To_String (Result.Path), Name));
   begin
      Result.Entry_Count := Result.Entry_Count + 1;
      if Revision.Available then
         Result.Entry_State_Checksum :=
           Mix_Checksum (Result.Entry_State_Checksum,
                         Long_Long_Integer (Revision_Checksum (Name, Revision)), Step => 1);
         return;
      end if;
      declare
         Full     : constant String := Hostkit.Fs.Join (To_String (Result.Path), Name);
         Kind     : Ada.Directories.File_Kind := Ada.Directories.Special_File;
         Size     : Long_Long_Integer := 0;
         Modified : Ada.Calendar.Time := Files.Types.Unknown_Time;
      begin
         begin
            Kind := Files.IO.Fs_Primitives.Kind (Full);
         exception
            when Swallowed : others =>
               Files.Diagnostics.Note (Swallowed, "Files.IO.Directory_States");
         end;

         if Kind = Ada.Directories.Ordinary_File then
            begin
               Size := Long_Long_Integer (Files.IO.Fs_Primitives.Size (Full));
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.IO.Directory_States");
                  Size := 0;
            end;
         end if;

         Result.Entry_State_Checksum :=
           Mix_Checksum (Result.Entry_State_Checksum, Long_Long_Integer (Entry_Checksum (Name, Kind, Size)), Step => 1);

         begin
            Modified := Files.IO.Fs_Primitives.Modification_Time (Full);
            if not Result.Latest_Modified_Known
              or else Modified > Result.Latest_Modified
            then
               Result.Latest_Modified := Modified;
               Result.Latest_Modified_Known := True;
            end if;
         exception
            when Swallowed : others =>
               Files.Diagnostics.Note (Swallowed, "Files.IO.Directory_States");
         end;
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.IO.Directory_States");
            Result.Entry_State_Checksum :=
              Mix_Checksum
                (Result.Entry_State_Checksum,
                 Long_Long_Integer (Entry_Checksum (Name, Ada.Directories.Special_File, 0)),
                 Step => 1);
      end;
   end Add_To_Signature;

   function Directory_State
     (Path : String)
      return Directory_Signature
   is
      Result    : Directory_Signature :=
        (Path                  => To_Unbounded_String (Path),
         Taken                 => True,
         Exists                => False,
         Entry_Count           => 0,
         Entry_State_Checksum  => 0,
         Latest_Modified       => Files.Types.Unknown_Time,
         Latest_Modified_Known => False, Left_Out => 0);

      procedure Add_Entry (Name : String) is
      begin
         Add_To_Signature (Result, Name);
      end Add_Entry;
   begin
      if not Files.IO.Fs_Primitives.Directory_Exists (Path)
      then
         return Result;
      end if;

      Result.Path := To_Unbounded_String (Files.IO.Fs_Primitives.Full_Name (Path));
      Result.Exists := True;
      For_Each_Entry (Path, Add_Entry'Access);
      return Result;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.IO.Directory_States");
         --  A bounded enumeration failure may happen after some entries were
         --  accumulated.  Once the scan is unavailable none of those partial
         --  counters or timestamps are authoritative.
         return Unknown_Signature (To_String (Result.Path));
   end Directory_State;

end Files.IO.Directory_States;
