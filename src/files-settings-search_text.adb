separate (Files.Settings)
   function Search_Text (Item : Saved_Search) return String is
      Result : Unbounded_String;

      procedure Add (Text : String) is
      begin
         if Length (Result) > 0 then
            Append (Result, '|');
         end if;
         for Letter of Text loop
            case Letter is
               when '%'    => Append (Result, "%25");
               when '|'    => Append (Result, "%7C");
               when others => Append (Result, Letter);
            end case;
         end loop;
      end Add;

      function Lower (Text : String) return String renames Files.Text_Case.To_Lower_Ascii;
      Choice : Files.Filter_Terms.Choices renames Item.Choice;
   begin
      Add (To_String (Item.Name));
      Add (To_String (Item.Folder));
      Add (To_String (Item.Words));
      Add (Lower (Choice.Place'Image));
      Add (if Choice.In_Contents then "contents" else "names");
      Add (Lower (Choice.Kind'Image));
      Add (Lower (Choice.Age'Image));
      Add (Lower (Choice.Size'Image));
      Add (if Choice.Pattern then "pattern" else "words");
      if Item.Sorted then
         Add (Sort_Field_Name (Item.Sort));
         Add (if Item.Ascending then "ascending" else "descending");
      end if;
      return To_String (Result);
   end Search_Text;
