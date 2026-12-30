separate (Files.Settings)
   function Read_Search (Text : String; Item : out Saved_Search) return Boolean is
      First : Positive := Text'First;
      Whole : Boolean := True;

      --  The next field, decoded; Whole turns False when there is none left.
      function Next return String is
         Bar : Natural;
      begin
         if First > Text'Last + 1 then
            Whole := False;
            return "";
         end if;
         Bar := Ada.Strings.Fixed.Index (Text (First .. Text'Last), "|");
         if Bar = 0 then
            Bar := Text'Last + 1;
         end if;
         declare
            Field  : constant String := Text (First .. Bar - 1);
            Result : Unbounded_String;
            Index  : Positive := Field'First;
         begin
            First := Bar + 1;
            while Index <= Field'Last loop
               if Starts_With (Field (Index .. Field'Last), "%25") then
                  Append (Result, '%');
                  Index := Index + 3;
               elsif Starts_With (Field (Index .. Field'Last), "%7C") then
                  Append (Result, '|');
                  Index := Index + 3;
               else
                  Append (Result, Field (Index));
                  Index := Index + 1;
               end if;
            end loop;
            return To_String (Result);
         end;
      end Next;

      --  A choice by its name; a name this version does not know makes the
      --  text no search, rather than another one than was saved.
      generic
         type Choice_Type is (<>);
      function Named (Name : String) return Choice_Type;

      function Named (Name : String) return Choice_Type is
      begin
         for Value in Choice_Type loop
            if Value'Image = Files.Text_Case.To_Upper_Ascii (Name) then
               return Value;
            end if;
         end loop;
         Whole := False;
         return Choice_Type'First;
      end Named;

      type Searched_In is (Names, Contents);
      type Read_As is (Words, Pattern);
      type Direction is (Ascending, Descending);
      function Place_Named is new Named (Files.Filter_Terms.Search_Place);
      function Kind_Named is new Named (Files.Filter_Terms.Item_Type);
      function Age_Named is new Named (Files.Filter_Terms.Age_Choice);
      function Size_Named is new Named (Files.Filter_Terms.Size_Choice);
      function Searched_Named is new Named (Searched_In);
      function Read_As_Named is new Named (Read_As);
      function Direction_Named is new Named (Direction);

      function Sort_Named (Name : String) return Files.Types.Sort_Field is
      begin
         for Field in Files.Types.Sort_Field loop
            if Sort_Field_Name (Field) = Name then
               return Field;
            end if;
         end loop;
         Whole := False;
         return Files.Types.Sort_Name;
      end Sort_Named;
   begin
      Item := (others => <>);
      if Text = "" then
         return False;
      end if;
      Item.Name := To_Unbounded_String (Next);
      Item.Folder := To_Unbounded_String (Next);
      Item.Words := To_Unbounded_String (Next);
      Item.Choice.Place := Place_Named (Next);
      Item.Choice.In_Contents := Searched_Named (Next) = Contents;
      Item.Choice.Kind := Kind_Named (Next);
      Item.Choice.Age := Age_Named (Next);
      Item.Choice.Size := Size_Named (Next);
      Item.Choice.Pattern := Read_As_Named (Next) = Pattern;
      Item.Sorted := First <= Text'Last + 1;
      if Item.Sorted then
         Item.Sort := Sort_Named (Next);
         Item.Ascending := Direction_Named (Next) = Ascending;
      end if;
      return Whole and then Saved_Search_Is_Valid (Item);
   end Read_Search;
