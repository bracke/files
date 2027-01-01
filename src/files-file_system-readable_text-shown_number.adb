separate (Files.File_System.Readable_Text)
function Shown_Number (Value : String; Is_Date : Boolean; From_1904 : Boolean := False) return String is
   --  As many decimals as a spreadsheet keeps of a number its size.
   Decimals : constant := 10;
   --  Larger, all its digits are before the point.
   Largest  : constant := 1.0E+15;
   --  The last day a spreadsheet knows, in 9999.
   Last_Day : constant := 2_958_465;
   Minutes_A_Day : constant := 1_440;

   function Two (Number : Natural) return String is
     ((if Number < 10 then "0" else "") & Natural_Text (Number));

   --  Day, counted from 30 December 1899, as a date: the days of the years
   --  since 1 March 0000, four centuries being 146 097 days.
   function Date_Of (Day : Natural) return String is
      Days  : constant Natural := Day + 693_899;
      Era   : constant Natural := Days / 146_097;
      Rest  : constant Natural := Days mod 146_097;
      Year  : constant Natural := (Rest - Rest / 1_460 + Rest / 36_524 - Rest / 146_096) / 365;
      Of_Year : constant Natural := Rest - (365 * Year + Year / 4 - Year / 100);
      Month : constant Natural := (5 * Of_Year + 2) / 153;
      Shown : constant Positive := (if Month < 10 then Month + 3 else Month - 9);
   begin
      return
        Natural_Text (Era * 400 + Year + (if Shown <= 2 then 1 else 0)) & "-" & Two (Shown) & "-"
        & Two (Of_Year - (153 * Month + 2) / 5 + 1);
   end Date_Of;

   Number : Long_Float;
begin
   if Value = "" or else (for some C of Value => C not in '0' .. '9' | '.' | '-' | '+' | 'e' | 'E') then
      return Value;
   end if;
   Number := Long_Float'Value (Value);
   if Is_Date and then Number in 0.0 .. Long_Float (Last_Day) then
      declare
         Minutes : constant Long_Long_Integer := Long_Long_Integer (Number * Long_Float (Minutes_A_Day));
         Day     : constant Natural :=
           Natural (Minutes / Minutes_A_Day) + (if From_1904 then 1_462 else 0);
         Minute  : constant Natural := Natural (Minutes mod Minutes_A_Day);
         Clock   : constant String := Two (Minute / 60) & ":" & Two (Minute mod 60);
      begin
         return
           (if Day = 0 then Clock
            elsif Minute = 0 then Date_Of (Day)
            else Date_Of (Day) & " " & Clock);
      end;
   elsif abs Number >= Largest or else Index (Value, ".") = 0 then
      return Value;
   end if;
   declare
      Text : String (1 .. 40);
      Last : Natural := Text'Last;
   begin
      Ada.Long_Float_Text_IO.Put (Text, Number, Aft => Decimals, Exp => 0);
      while Text (Last) = '0' loop
         Last := Last - 1;
      end loop;
      if Text (Last) = '.' then
         Last := Last - 1;
      end if;
      --  One too small for that many decimals stays as it is.
      return
        (if Trim (Text (1 .. Last), Ada.Strings.Both) in "0" | "-0" and then Number /= 0.0 then Value
         else Trim (Text (1 .. Last), Ada.Strings.Both));
   end;
exception
   when Constraint_Error =>
      return Value;
end Shown_Number;
