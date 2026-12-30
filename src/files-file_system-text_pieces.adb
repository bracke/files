with Ada.Strings.Unbounded;

with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Files.Jobs.Context;
with Files.Text_Encoding;

with GNAT.OS_Lib;

package body Files.File_System.Text_Pieces is

   procedure Read
     (Path    : String;
      Visit   : not null access function (Piece : String) return Boolean;
      Is_Text : out Boolean;
      Whole   : out Boolean)
   is
      use Ada.Strings.Unbounded;
      use Files.Text_Encoding;
      use type GNAT.OS_Lib.File_Descriptor;

      --  Bytes read at a time.
      Block      : constant := 64 * 1024;
      --  The most read of a file.
      Max_Bytes  : constant Long_Long_Integer := 2 ** 30;
      --  A line longer than this is handed over in pieces, each beginning with the
      --  last Overlap bytes of the one before.
      Long_Line  : constant := 512 * 1024;
      Overlap    : constant := 4 * 1024;

      File       : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Bytes      : String (1 .. Block);
      Got        : Integer;
      Taken      : Long_Long_Integer := 0;
      --  What was read and not yet handed over.
      Pending    : Unbounded_String;
      Layout     : Utf16_Layout := Not_Utf16;
      Begun      : Boolean := False;
      Go_On      : Boolean := True;

      procedure Close is
      begin
         if File /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (File);
            File := GNAT.OS_Lib.Invalid_FD;
         end if;
      end Close;

      --  The last byte of Raw's last line end; 0 when it has none.
      function Last_Line_End (Raw : String) return Natural is
      begin
         if Layout = Not_Utf16 then
            for Index in reverse Raw'Range loop
               if Raw (Index) = ASCII.LF then
                  return Index;
               end if;
            end loop;
            return 0;
         end if;
         --  A UTF-16 unit is two bytes, one of a line feed's 0.
         for Unit in reverse 0 .. Raw'Length / 2 - 1 loop
            declare
               First  : constant Character := Raw (Raw'First + 2 * Unit);
               Second : constant Character := Raw (Raw'First + 2 * Unit + 1);
            begin
               if (if Layout in Little_Endian_Marked | Little_Endian
                   then First = ASCII.LF and then Second = ASCII.NUL
                   else First = ASCII.NUL and then Second = ASCII.LF)
               then
                  return Raw'First + 2 * Unit + 1;
               end if;
            end;
         end loop;
         return 0;
      end Last_Line_End;

      --  The last byte at or before Last that ends a character of Raw.
      function Character_End (Raw : String; Last : Natural) return Natural is
      begin
         if Layout = Not_Utf16 then
            return Raw'First + Trim_To_Character (Raw (Raw'First .. Last))'Length - 1;
         end if;
         declare
            Units : constant Natural := (Last - Raw'First + 1) / 2;
            Final : constant Natural := Raw'First + 2 * Units - 1;
            High  : constant Character :=
              (if Units = 0 then ASCII.NUL
               elsif Layout in Little_Endian_Marked | Little_Endian then Raw (Final)
               else Raw (Final - 1));
         begin
            --  Not between the halves of a pair.
            return (if Character'Pos (High) in 16#D8# .. 16#DB# then Final - 2 else Final);
         end;
      end Character_End;

      --  Raw's text, of a piece of the file.
      function Text_Of (Raw : String) return String is
        (if Layout = Not_Utf16 then Searchable_Text (Raw, Complete => True) else From_Utf16 (Raw, Layout));

      --  Hand over what was read, as far as its last whole line; all of it at
      --  the file's end.
      procedure Hand_Over (At_End : Boolean) is
         Raw  : constant String := To_String (Pending);
         Last : Natural := (if At_End then Raw'Last else Last_Line_End (Raw));
         Kept : Natural := 0;
      begin
         if Last = 0 and then Raw'Length >= Long_Line then
            Last := Character_End (Raw, Raw'Last);
            Kept := Last - Character_End (Raw, Last - Overlap);
         end if;
         if Last = 0 then
            return;
         end if;
         Go_On := Visit (Text_Of (Raw (Raw'First .. Last)));
         Pending := To_Unbounded_String (Raw (Last - Kept + 1 .. Raw'Last));
         --  The mark was the first piece's.
         Layout :=
           (case Layout is
               when Little_Endian_Marked => Little_Endian,
               when Big_Endian_Marked    => Big_Endian,
               when others               => Layout);
      end Hand_Over;
   begin
      Is_Text := False;
      Whole := False;
      File := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
      if File = GNAT.OS_Lib.Invalid_FD then
         return;
      end if;
      loop
         Got := GNAT.OS_Lib.Read (File, Bytes'Address, Block);
         if Got < 0 then
            Close;
            return;
         end if;
         Append (Pending, Bytes (1 .. Got));
         Taken := Taken + Long_Long_Integer (Got);
         if not Begun then
            --  Its first bytes say whether it is text, and in what encoding.
            Begun := True;
            Layout := Utf16_Layout_Of (Bytes (1 .. Got));
            if Got = 0 or else Looks_Binary (Text_Of (Bytes (1 .. Got))) then
               Whole := True;
               Close;
               return;
            end if;
            Is_Text := True;
         end if;
         Hand_Over (At_End => Got = 0);
         Whole := Got = 0;
         exit when Whole or else Taken >= Max_Bytes or else not Go_On
           or else Files.Jobs.Context.Cancelled;
      end loop;
      Close;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         Close;
         Whole := False;
   end Read;

end Files.File_System.Text_Pieces;
