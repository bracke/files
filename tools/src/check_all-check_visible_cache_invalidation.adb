separate (Check_All)
   procedure Check_Visible_Cache_Invalidation is
      --  The filter and search state the visible rows are computed from,
      --  read as text.
      Writes : constant array (Positive range <>) of Unbounded_String :=
        [To_Unbounded_String ("model.filter :="),
         To_Unbounded_String ("model.filter.text :="),
         To_Unbounded_String ("search_results_active :=")];

      --  A comment on a line, or in the comment block right above it, that
      --  says why a write there changes nothing the visible rows depend on.
      Annotation : constant String := "--  visible-rows-safe:";

      --  The vector's own operations that change it.
      function Is_Vector_Write (Name : String) return Boolean is
        (Name in "clear" | "append" | "prepend" | "delete" | "delete_first" | "delete_last" | "insert"
               | "insert_space" | "move" | "swap" | "set_length" | "reverse_elements" | "replace_element"
               | "update_element" | "reference" | "assign");

      --  The first write Toks makes to the items vector -- any "X.Items", or
      --  a name that renames it or one of its elements -- or "": assigned
      --  whole, an element or an element's component assigned ("X.Items (I)
      --  := ...", "X.Items (I).Hidden := ..."), changed by a vector
      --  operation (Append, Replace_Element, Update_Element, ...), or sorted
      --  (Sort_Items (X.Items, ...)).
      function Items_Write (Toks : Tokens.Token_List) return String is
         use Tokens;
         Aliases : Key_Sets.Set;

         --  Index past the parenthesized group opening at Index.
         function Past_Group (Index : Positive) return Positive is
            Depth : Natural := 0;
            Here  : Positive := Index;
         begin
            while Here <= Toks.Last_Index loop
               if Symbol_At (Toks, Here, "(") then
                  Depth := Depth + 1;
               elsif Symbol_At (Toks, Here, ")") then
                  Depth := Depth - 1;
                  if Depth = 0 then
                     return Here + 1;
                  end if;
               end if;
               Here := Here + 1;
            end loop;
            return Here;
         end Past_Group;

         --  Whether the designator ending at Last is a vector or element
         --  written: what follows it is an index, components and ":=", or a
         --  vector operation.
         function Written (Last : Positive) return String is
            Here : Positive := Last + 1;
         begin
            if Symbol_At (Toks, Here, "(") then
               Here := Past_Group (Here);
            end if;
            while Symbol_At (Toks, Here, ".") and then Here < Toks.Last_Index and then Toks (Here + 1).Kind = Word loop
               if Is_Vector_Write (To_String (Toks (Here + 1).Text)) then
                  return To_String (Toks (Here + 1).Text);
               end if;
               Here := Here + 2;
               if Symbol_At (Toks, Here, "(") then
                  Here := Past_Group (Here);
               end if;
            end loop;
            return (if Symbol_At (Toks, Here, ":=") then ":=" else "");
         end Written;

         --  Whether the word at Index designates the items: "X.Items" or an alias.
         function Designates (Index : Positive) return Boolean is
           ((Word_At (Toks, Index, "items") and then Symbol_At (Toks, Index - 1, ".")
             and then Index > 2 and then Toks (Index - 2).Kind = Word
             --  Files.Items is the item record's package, no vector.
             and then not Word_At (Toks, Index - 2, "files"))
            or else (Toks (Index).Kind = Word and then Aliases.Contains (To_String (Toks (Index).Text))
                     and then not Symbol_At (Toks, Index - 1, ".")));
      begin
         --  Aliases first: "Name : T renames X.Items;" or "... renames X.Items (I);".
         for Index in 2 .. Toks.Last_Index loop
            if Word_At (Toks, Index, "renames") then
               declare
                  Here : Positive := Index + 1;
               begin
                  while Here < Toks.Last_Index and then Toks (Here).Kind = Word and then Symbol_At (Toks, Here + 1, ".")
                  loop
                     Here := Here + 2;
                  end loop;
                  if Word_At (Toks, Here, "items") and then Here > Index + 1 then
                     --  The declared name: the word before the ':' that starts it.
                     for Back in reverse 1 .. Index - 1 loop
                        exit when Symbol_At (Toks, Back, ";");
                        if Symbol_At (Toks, Back, ":") and then Back > 1 and then Toks (Back - 1).Kind = Word then
                           Aliases.Include (To_String (Toks (Back - 1).Text));
                           exit;
                        end if;
                     end loop;
                  end if;
               end;
            end if;
         end loop;
         for Index in 1 .. Toks.Last_Index loop
            if Word_At (Toks, Index, "sort_items") and then Symbol_At (Toks, Index + 1, "(")
              and then Index + 4 <= Toks.Last_Index
              and then (Designates (Index + 4) or else Designates (Index + 2))
            then
               return "sort_items";
            elsif Toks (Index).Kind = Word and then Designates (Index) then
               declare
                  Write : constant String := Written (Index);
               begin
                  if Write /= "" then
                     return Write;
                  end if;
               end;
            end if;
         end loop;
         return "";
      end Items_Write;

      --  Text lowered, with every run of blanks and line ends one space.
      function Collapsed (Text : String) return String is
         Result : Unbounded_String;
         Blank  : Boolean := False;
      begin
         for C of Ada.Characters.Handling.To_Lower (Text) loop
            if C in ' ' | ASCII.HT | ASCII.LF | ASCII.CR then
               Blank := True;
            else
               if Blank and then Length (Result) > 0 then
                  Append (Result, ' ');
               end if;
               Blank := False;
               Append (Result, C);
            end if;
         end loop;
         return To_String (Result);
      end Collapsed;

      --  Raw with each line an annotation covers blanked: the line itself,
      --  or the lines after a comment block that holds one.
      function Unannotated (Raw : String) return String is
         Result  : Unbounded_String;
         Covered : Boolean := False;

         procedure Line (Item : String; Number : Positive) is
            pragma Unreferenced (Number);
            Trimmed : constant String := Ada.Strings.Fixed.Trim (Item, Ada.Strings.Both);
            Comment : constant Boolean :=
              Trimmed'Length >= 2 and then Trimmed (Trimmed'First .. Trimmed'First + 1) = "--";
            Says    : constant Boolean := Ada.Strings.Fixed.Index (Item, Annotation) > 0;
         begin
            if Comment then
               Covered := Covered or else Says;
               Append (Result, Item & ASCII.LF);
            else
               Append (Result, (if Covered or else Says then "" else Item) & ASCII.LF);
               Covered := False;
            end if;
         end Line;
      begin
         For_Each_Line (Raw, Line'Access);
         return To_String (Result);
      end Unannotated;

      --  Each subprogram of Raw (a unit's source, Subunit when it is a
      --  subunit) that writes what the visible rows are computed from with
      --  no Invalidate_Visible, passed to Found with what it writes.
      procedure Check_Text
        (Raw     : String;
         Found   : not null access procedure (Subprogram, Write : String))
      is
         Code    : constant String := Code_Of (Unannotated (Raw));
         Indent  : constant Natural := (if Ada.Strings.Fixed.Index (Code, "separate (") > 0 then 0 else 3);
         Pad     : constant String (1 .. Indent) := [others => ' '];
         Name    : Unbounded_String;
         Body_Of : Unbounded_String;

         --  The name a top-level subprogram header at Indent declares, or "".
         function Header_Name (Line : String) return String is
         begin
            for Word in 1 .. 2 loop
               declare
                  Lead : constant String := Pad & (if Word = 1 then "procedure " else "function ");
               begin
                  if Line'Length > Lead'Length and then Line (Line'First .. Line'First + Lead'Length - 1) = Lead then
                     declare
                        Rest : constant String := Line (Line'First + Lead'Length .. Line'Last);
                        Stop : Natural := Rest'First;
                     begin
                        while Stop <= Rest'Last and then Rest (Stop) not in ' ' | '(' | ';' loop
                           Stop := Stop + 1;
                        end loop;
                        return Rest (Rest'First .. Stop - 1);
                     end;
                  end if;
               end;
            end loop;
            return "";
         end Header_Name;

         --  Judge the subprogram read so far, and forget it.
         procedure Judge is
            Text : constant String := Collapsed (To_String (Body_Of));
         begin
            if Length (Name) > 0 and then Ada.Strings.Fixed.Index (Text, "invalidate_visible") = 0 then
               declare
                  Write : constant String := Items_Write (Tokens.Tokens_Of (To_String (Body_Of)));
               begin
                  if Write /= "" then
                     Found (To_String (Name), "the items (" & Write & ")");
                  end if;
               end;
               for Write of Writes loop
                  if Ada.Strings.Fixed.Index (Text, To_String (Write)) > 0 then
                     Found (To_String (Name), "'" & To_String (Write) & "'");
                  end if;
               end loop;
            end if;
            Name := Null_Unbounded_String;
            Body_Of := Null_Unbounded_String;
         end Judge;

         procedure Visit (Line : String) is
         begin
            --  An expression function (or a declaration) has no "end Name;":
            --  the next header at the same level closes it, so what follows
            --  one is never left unchecked.
            if Header_Name (Line) /= "" then
               Judge;
               Name := To_Unbounded_String (Header_Name (Line));
               Body_Of := To_Unbounded_String (Line);
               return;
            elsif Length (Name) = 0 then
               return;
            end if;
            Append (Body_Of, ASCII.LF & Line);
            if Line = Pad & "end " & To_String (Name) & ";" then
               Judge;
            end if;
         end Visit;

         First : Positive := Code'First;
      begin
         for Index in Code'Range loop
            if Code (Index) = ASCII.LF then
               Visit (Code (First .. Index - 1));
               First := Index + 1;
            end if;
         end loop;
         if First <= Code'Last then
            Visit (Code (First .. Code'Last));
         end if;
         Judge;
      end Check_Text;

      procedure Check_File (Path : String) is
         procedure Found (Subprogram, Write : String) is
         begin
            Report (Path & ": " & Subprogram & " writes " & Write
                    & " without Invalidate_Visible: the visible-row cache would serve old rows");
         end Found;
      begin
         Check_Text (To_String (Project_Tools.Text.Read_Text_File (Path)), Found'Access);
      end Check_File;

      function Flags (Text : String) return Boolean is
         Any : Boolean := False;

         procedure Found (Subprogram, Write : String) is
            pragma Unreferenced (Subprogram, Write);
         begin
            Any := True;
         end Found;
      begin
         Check_Text (Text, Found'Access);
         return Any;
      end Flags;

      LF : constant Character := ASCII.LF;

      function Proc (Statements : String) return String is
        ("   procedure P (Model : in out Window_Model) is" & LF & "   begin" & LF & Statements & LF & "   end P;");

      --  What the check must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample (Proc ("      Model.Items.Append (Item);"), Flagged => True),
         Sample (Proc ("      Model.Items.Replace_Element (I, Item);"), Flagged => True),
         Sample (Proc ("      Model.Items (I).Hidden := True;"), Flagged => True),
         Sample (Proc ("      Model.Items (I) := Item;"), Flagged => True),
         Sample (Proc ("      M.Items.Update_Element (I, Hide'Access);"), Flagged => True),
         Sample (Proc ("      declare" & LF & "         L : Item_Vectors.Vector renames Model.Items;" & LF
                       & "      begin" & LF & "         L.Delete (1);" & LF & "      end;"), Flagged => True),
         Sample (Proc ("      declare" & LF & "         E : Directory_Item renames Model.Items (I);" & LF
                       & "      begin" & LF & "         E.Name := N;" & LF & "      end;"), Flagged => True),
         Sample (Proc ("      Model.Items.Append (Item);" & LF & "      Invalidate_Visible (Model);"),
                 Flagged => False),
         Sample (Proc ("      --  visible-rows-safe: only the extra info changes." & LF
                       & "      Model.Items.Replace_Element (I, Item);"), Flagged => False),
         Sample (Proc ("      X := Model.Items (I).Name;" & LF & "      Y := Model.Items.Element (I);"),
                 Flagged => False)];
   begin
      Require_Tells_Apart
        ("Check_Visible_Cache_Invalidation", "sample", Samples, Flags'Access,
         Flagged_Is => "a write without Invalidate_Visible", Quiet_Is => "a read or an annotated write");
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-model*.adb", Generated_Directories) loop
         Check_File (To_String (Item));
      end loop;
   end Check_Visible_Cache_Invalidation;
