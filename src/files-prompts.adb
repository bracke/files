with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Text_Case;

package body Files.Prompts is

   use Ada.Strings.Unbounded;

   --  Name against one pattern, both already folded.
   function Glob (Name : String; Pattern : String) return Boolean is
      --  The classic two-pointer match, going back to the last "*" on a
      --  mismatch: linear in practice, no recursion.
      N, P       : Natural := 0;
      Star       : Integer := -1;
      Star_Match : Natural := 0;
   begin
      while N < Name'Length loop
         if P < Pattern'Length
           and then (Pattern (Pattern'First + P) = '?' or else Pattern (Pattern'First + P) = Name (Name'First + N))
         then
            N := N + 1;
            P := P + 1;
         elsif P < Pattern'Length and then Pattern (Pattern'First + P) = '*' then
            Star := P;
            Star_Match := N;
            P := P + 1;
         elsif Star >= 0 then
            P := Star + 1;
            Star_Match := Star_Match + 1;
            N := Star_Match;
         else
            return False;
         end if;
      end loop;
      while P < Pattern'Length and then Pattern (Pattern'First + P) = '*' loop
         P := P + 1;
      end loop;
      return P = Pattern'Length;
   end Glob;

   function Matches (Name : String; Pattern : String) return Boolean is
      Folded_Name : constant String := Files.Text_Case.Fold_Case (Name);
      First       : Positive := Pattern'First;
   begin
      while First <= Pattern'Last loop
         declare
            Stop : Natural := Ada.Strings.Fixed.Index (Pattern (First .. Pattern'Last), ";");
         begin
            if Stop = 0 then
               Stop := Pattern'Last + 1;
            end if;
            declare
               One : constant String :=
                 Files.Text_Case.Fold_Case (Ada.Strings.Fixed.Trim (Pattern (First .. Stop - 1), Ada.Strings.Both));
            begin
               if One /= "" then
                  if Ada.Strings.Fixed.Index (One, "*") = 0 and then Ada.Strings.Fixed.Index (One, "?") = 0 then
                     if Ada.Strings.Fixed.Index (Folded_Name, One) > 0 then
                        return True;
                     end if;
                  elsif Glob (Folded_Name, One) then
                     return True;
                  end if;
               end if;
            end;
            First := Stop + 1;
         end;
      end loop;
      return False;
   end Matches;

   --  Name's stem and extension: "photo.jpg" is "photo" and "jpg"; a name
   --  with no dot past its first character has no extension.
   procedure Split (Name : String; Stem : out Unbounded_String; Extension : out Unbounded_String) is
      Dot : constant Natural := Ada.Strings.Fixed.Index (Name, ".", Ada.Strings.Backward);
   begin
      if Dot <= Name'First or else Dot = Name'Last then
         Stem := To_Unbounded_String (Name);
         Extension := Null_Unbounded_String;
      else
         Stem := To_Unbounded_String (Name (Name'First .. Dot - 1));
         Extension := To_Unbounded_String (Name (Dot + 1 .. Name'Last));
      end if;
   end Split;

   --  Number padded with zeros to at least Width digits.
   function Padded (Number : Positive; Width : Positive) return String is
      Image : constant String := Positive'Image (Number);
      Text  : constant String := Image (Image'First + 1 .. Image'Last);
   begin
      return (if Text'Length >= Width then Text else [1 .. Width - Text'Length => '0'] & Text);
   end Padded;

   --  Template's new name for Name, the Number-th.
   function From_Template (Name : String; Template : String; Number : Positive) return String is
      Stem      : Unbounded_String;
      Extension : Unbounded_String;
      Result    : Unbounded_String;
      Index     : Positive := Template'First;
   begin
      Split (Name, Stem, Extension);
      while Index <= Template'Last loop
         if Template (Index) = '#' then
            declare
               Run : Natural := 0;
            begin
               while Index <= Template'Last and then Template (Index) = '#' loop
                  Run := Run + 1;
                  Index := Index + 1;
               end loop;
               Append (Result, Padded (Number, Run));
            end;
         else
            if Template (Index) = '*' then
               Append (Result, Stem);
            else
               Append (Result, Template (Index));
            end if;
            Index := Index + 1;
         end if;
      end loop;
      if Ada.Strings.Fixed.Index (Template, ".") = 0 and then Length (Extension) > 0 then
         Append (Result, "." & Extension);
      end if;
      return To_String (Result);
   end From_Template;

   function Renamed
     (Names    : Files.Types.String_Vectors.Vector;
      Template : String;
      Taken    : Files.Types.String_Vectors.Vector;
      Problem  : out Rename_Problem)
      return Files.Types.String_Vectors.Vector
   is
      Slash  : constant Natural := Ada.Strings.Fixed.Index (Template, "/");
      Result : Files.Types.String_Vectors.Vector;
   begin
      Problem := No_Problem;
      if Template = "" or else Template = "/" then
         Problem := Rename_Empty;
         return Names;
      end if;
      for Index in Names.First_Index .. Names.Last_Index loop
         declare
            Name : constant String := To_String (Names (Index));
            New_Name : constant String :=
              (if Slash > 0 then Name else From_Template (Name, Template, Index - Names.First_Index + 1));
         begin
            Result.Append (To_Unbounded_String (New_Name));
         end;
      end loop;
      if Slash > 0 then
         --  The replacement, applied with the text before the slash found
         --  anywhere in each name.
         declare
            Old_Text : constant String := Template (Template'First .. Slash - 1);
            New_Text : constant String := Template (Slash + 1 .. Template'Last);
         begin
            for Index in Result.First_Index .. Result.Last_Index loop
               declare
                  Name : Unbounded_String := Result (Index);
                  From : Positive := 1;
                  Hit  : Natural;
               begin
                  if Old_Text /= "" then
                     loop
                        exit when From > Length (Name);
                        Hit := Ada.Strings.Unbounded.Index (Name, Old_Text, From);
                        exit when Hit = 0;
                        Replace_Slice (Name, Hit, Hit + Old_Text'Length - 1, New_Text);
                        From := Hit + New_Text'Length;
                     end loop;
                  end if;
                  Result.Replace_Element (Index, Name);
               end;
            end loop;
         end;
      end if;
      --  Every name one the folder can hold, none twice, none another's.
      for Index in Result.First_Index .. Result.Last_Index loop
         declare
            Name : constant String := To_String (Result (Index));
         begin
            if Name = "" or else Name = "." or else Name = ".."
              or else Ada.Strings.Fixed.Index (Name, "/") > 0
              or else Ada.Strings.Fixed.Index (Name, "\") > 0
            then
               Problem := Rename_Invalid;
               return Result;
            end if;
            for Other in Result.First_Index .. Index - 1 loop
               if Files.Text_Case.Fold_Case (To_String (Result (Other))) = Files.Text_Case.Fold_Case (Name) then
                  Problem := Rename_Duplicate;
                  return Result;
               end if;
            end loop;
            if Taken.Contains (Result (Index)) and then not Names.Contains (Result (Index)) then
               Problem := Rename_Taken;
               return Result;
            end if;
         end;
      end loop;
      return Result;
   end Renamed;

   function Server_Address (Text : String) return String is
      Typed : constant String := Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both);
      Mark  : constant Natural := Ada.Strings.Fixed.Index (Typed, "://");

      --  Server and what follows, with / between: Rest's first character
      --  must start a server's name.
      function Smb (Rest : String) return String is
         Path : String := Rest;
      begin
         for Item of Path loop
            if Item = '\' then
               Item := '/';
            end if;
         end loop;
         if Path = "" or else Path (Path'First) in '/' | '.' | '~' | ':'
           or else Ada.Strings.Fixed.Index (Path, " ") in 1 .. Ada.Strings.Fixed.Index (Path & "/", "/")
         then
            return "";
         end if;
         return "smb://" & Path;
      end Smb;
   begin
      if Typed = "" then
         return "";
      elsif Mark > Typed'First then
         declare
            Scheme : constant String := Files.Text_Case.To_Lower_Ascii (Typed (Typed'First .. Mark - 1));
            Rest   : constant String := Typed (Mark + 3 .. Typed'Last);
         begin
            if Rest = "" or else (for some Item of Scheme => Item not in 'a' .. 'z' | '0' .. '9' | '+' | '-' | '.')
              or else Scheme = "file"
            then
               return "";
            end if;
            return (if Scheme = "ssh" then "sftp" else Scheme) & "://" & Rest;
         end;
      elsif Typed'Length > 2 and then Typed (Typed'First .. Typed'First + 1) in "\\" | "//" then
         return Smb (Typed (Typed'First + 2 .. Typed'Last));
      elsif Ada.Strings.Fixed.Index (Typed, "\") > 0
        or else (Typed'Length >= 2 and then Typed (Typed'First + 1) = ':')
      then
         --  A Windows path, not a server.
         return "";
      end if;
      return Smb (Typed);
   end Server_Address;

   function Without_Password (Address : String) return String is
      Mark  : constant Natural := Ada.Strings.Fixed.Index (Address, "://");
      First : constant Positive := (if Mark = 0 then Address'First else Mark + 3);
      Stop  : Natural := Ada.Strings.Fixed.Index (Address (First .. Address'Last), "/");
      Sign  : Natural;
      Colon : Natural;

      --  Whether Text can be a server's name, with its port when it has one.
      function Is_Server (Text : String) return Boolean is
         Port : constant Natural := Ada.Strings.Fixed.Index (Text, ":", Ada.Strings.Backward);
      begin
         return Port = 0 or else Text (Text'First) = '['
           or else (for all Item of Text (Port + 1 .. Text'Last) => Item in '0' .. '9');
      end Is_Server;
   begin
      if Stop = 0 then
         Stop := Address'Last + 1;
      end if;
      --  A password may hold an @ itself: the server's name follows the last.
      Sign := Ada.Strings.Fixed.Index (Address (First .. Stop - 1), "@", Ada.Strings.Backward);
      if not Is_Server (Address ((if Sign = 0 then First else Sign + 1) .. Stop - 1)) then
         --  user:pa/ss@host: what stands before the / is no server but the
         --  start of a password holding one.
         Sign := Ada.Strings.Fixed.Index (Address (First .. Address'Last), "@", Ada.Strings.Backward);
      end if;
      if Sign = 0 then
         return Address;
      end if;
      Colon := Ada.Strings.Fixed.Index (Address (First .. Sign - 1), ":");
      return (if Colon = 0 then Address else Address (Address'First .. Colon - 1) & Address (Sign .. Address'Last));
   end Without_Password;

   function Without_Password_In (Text : String; Address : String) return String is
      Shown  : constant String := Without_Password (Address);
      Rest   : Unbounded_String := To_Unbounded_String (Text);
      Result : Unbounded_String;
      Found  : Natural;
   begin
      --  The address as it was given, whatever its password holds.
      if Shown /= Address then
         loop
            Found := Index (Rest, Address);
            exit when Found = 0;
            Append (Result, Slice (Rest, 1, Found - 1) & Shown);
            Delete (Rest, 1, Found + Address'Length - 1);
         end loop;
         Rest := Result & Rest;
         Result := Null_Unbounded_String;
      end if;
      --  And any address spelled otherwise (its password escaped), up to
      --  the blank or quote that ends it.
      loop
         Found := Index (Rest, "://");
         exit when Found = 0;
         declare
            Line : constant String := To_String (Rest);
            Stop : Natural := Found;
         begin
            while Stop <= Line'Last and then Line (Stop) > ' ' and then Line (Stop) not in '"' | ''' | '<' | '>' loop
               Stop := Stop + 1;
            end loop;
            Append (Result, Line (1 .. Found - 1) & Without_Password (Line (Found .. Stop - 1)));
            Rest := To_Unbounded_String (Line (Stop .. Line'Last));
         end;
      end loop;
      return To_String (Result & Rest);
   end Without_Password_In;

end Files.Prompts;
