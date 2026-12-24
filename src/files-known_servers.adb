with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Diagnostics;
with Files.IO.Capped_Files;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Files.Prompts;
with Hostkit.Fs;

package body Files.Known_Servers is

   use Ada.Strings.Unbounded;
   use type Files.IO.Capped_Files.Read_Status;

   --  Ten addresses: far below this.
   Max_Bytes : constant := 64 * 1024;

   LF : constant Character := ASCII.LF;

   function Path_For (Settings_Path : String) return String is
     (if Settings_Path = "" then ""
      else Hostkit.Fs.Join (Files.IO.Fs_Primitives.Parent_Directory (Settings_Path), "servers.conf"));

   function With_First
     (Known   : Files.Types.String_Vectors.Vector;
      Address : String)
      return Files.Types.String_Vectors.Vector
   is
      Result : Files.Types.String_Vectors.Vector;
   begin
      Result.Append (To_Unbounded_String (Address));
      for Server of Known loop
         exit when Natural (Result.Length) >= Kept;
         if To_String (Server) /= Address then
            Result.Append (Server);
         end if;
      end loop;
      return Result;
   end With_First;

   function Load (Settings_Path : String) return Files.Types.String_Vectors.Vector is
      Source : constant String := Path_For (Settings_Path);
      Status : Files.IO.Capped_Files.Read_Status;
      Result : Files.Types.String_Vectors.Vector;
   begin
      if Source = "" or else Files.IO.Fs_Primitives.Entry_Is_Absent (Source) then
         return Result;
      end if;
      declare
         Text  : constant String :=
           Files.IO.Capped_Files.Read_Capped (Source, Max_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
         First : Positive := Text'First;
      begin
         if Status /= Files.IO.Capped_Files.Read_Complete then
            return Result;
         end if;
         while First <= Text'Last and then Natural (Result.Length) < Kept loop
            declare
               Stop : Natural := Ada.Strings.Fixed.Index (Text (First .. Text'Last), String'(1 => LF));
            begin
               if Stop = 0 then
                  Stop := Text'Last + 1;
               end if;
               declare
                  Line : constant String :=
                    Ada.Strings.Fixed.Trim (Text (First .. Stop - 1), Ada.Strings.Both);
               begin
                  if Line /= "" and then Line (Line'First) /= '#' then
                     Result.Append (To_Unbounded_String (Files.Prompts.Without_Password (Line)));
                  end if;
               end;
               First := Stop + 1;
            end;
         end loop;
      end;
      return Result;
   exception
      when Failure : others =>
         --  A list that cannot be read is no list: nothing else depends on it.
         Files.Diagnostics.Note (Failure, "Files.Known_Servers");
         return Files.Types.String_Vectors.Empty_Vector;
   end Load;

   procedure Remember (Settings_Path : String; Address : String) is
      Target  : constant String := Path_For (Settings_Path);
      Servers : constant Files.Types.String_Vectors.Vector :=
        With_First (Load (Settings_Path), Files.Prompts.Without_Password (Address));

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         for Server of Servers loop
            String'Write (Stream, To_String (Server) & LF);
         end loop;
      end Write;
   begin
      if Target = "" or else Ada.Strings.Fixed.Index (Address, String'(1 => LF)) > 0 then
         return;
      end if;
      if not Files.IO.Durable_Writes.Published (Files.IO.Durable_Writes.Write_And_Publish (Target, Write'Access)) then
         Files.Diagnostics.Trace ("Files.Known_Servers", "servers=not-saved");
      end if;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Known_Servers");
   end Remember;

end Files.Known_Servers;
