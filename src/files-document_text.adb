with Ada.Strings.Unbounded;

package body Files.Document_Text is

   use type Interfaces.Unsigned_16;

   --  A byte that goes on with a character begins with the bits 10.
   function Begins (Item : Character) return Boolean is (Character'Pos (Item) not in 16#80# .. 16#BF#);

   function Is_Placed (Box : Page_Box) return Boolean is (Box.Right > Box.Left and then Box.Bottom > Box.Top);

   --  Whether a character is on the line the box before it is on: its middle
   --  is between that box's top and bottom.
   function Same_Line (Before, Box : Page_Box) return Boolean is
     (Box.Top + (Box.Bottom - Box.Top) / 2 in Before.Top .. Before.Bottom);

   function Boxes_Of (Page : Page_Text; First : Positive; Last : Natural) return Box_Vectors.Vector is
      Found : Box_Vectors.Vector;
      --  The character the byte looked at belongs to.
      Index : Natural := 0;
   begin
      for Byte in 1 .. Natural'Min (Last, Ada.Strings.Unbounded.Length (Page.Text)) loop
         if Begins (Ada.Strings.Unbounded.Element (Page.Text, Byte)) then
            Index := Index + 1;
            if Byte >= First and then Index <= Natural (Page.Boxes.Length) then
               declare
                  Box : constant Page_Box := Page.Boxes (Index);
               begin
                  if not Is_Placed (Box) then
                     null;
                  elsif Found.Is_Empty or else not Same_Line (Found.Last_Element, Box) then
                     Found.Append (Box);
                  else
                     Found.Replace_Element
                       (Found.Last_Index,
                        (Left   => Interfaces.Unsigned_16'Min (Found.Last_Element.Left, Box.Left),
                         Top    => Interfaces.Unsigned_16'Min (Found.Last_Element.Top, Box.Top),
                         Right  => Interfaces.Unsigned_16'Max (Found.Last_Element.Right, Box.Right),
                         Bottom => Interfaces.Unsigned_16'Max (Found.Last_Element.Bottom, Box.Bottom)));
                  end if;
               end;
            end if;
         end if;
      end loop;
      return Found;
   end Boxes_Of;

   function Place_At (Page : Page_Text; X, Y : Natural) return Positive is
      Text  : constant String := Ada.Strings.Unbounded.To_String (Page.Text);
      Index : Natural := 0;
      --  The nearest character so far: how far it is from the pointer, its
      --  first byte, and whether the pointer is on its second half.
      Best_Down, Best_Across : Natural := Natural'Last;
      Best_Byte  : Natural := 0;
      Best_After : Boolean := False;

      function Outside (Position, Low, High : Natural) return Natural is
        (if Position < Low then Low - Position elsif Position > High then Position - High else 0);
   begin
      for Byte in Text'Range loop
         if Begins (Text (Byte)) then
            Index := Index + 1;
            exit when Index > Natural (Page.Boxes.Length);
            if Is_Placed (Page.Boxes (Index)) then
               declare
                  Box    : constant Page_Box := Page.Boxes (Index);
                  Top    : constant Natural := Natural (Box.Top);
                  Bottom : constant Natural := Natural (Box.Bottom);
                  --  The room between two lines is the nearer one's.
                  Half   : constant Natural := (Bottom - Top) / 2;
                  Down   : constant Natural :=
                    Outside (Y, Natural'Max (0, Top - Half), Bottom + Half);
                  Across : constant Natural := Outside (X, Natural (Box.Left), Natural (Box.Right));
               begin
                  if Down < Best_Down
                    or else (Down = Best_Down
                             and then (Across < Best_Across
                                       or else (Across = Best_Across and then Y in Top .. Bottom)))
                  then
                     Best_Down := Down;
                     Best_Across := Across;
                     Best_Byte := Byte;
                     Best_After := X > (Natural (Box.Left) + Natural (Box.Right)) / 2;
                  end if;
               end;
            end if;
         end if;
      end loop;
      if Best_Byte = 0 then
         return 1;
      elsif Best_After then
         --  Past every byte of the character.
         loop
            Best_Byte := Best_Byte + 1;
            exit when Best_Byte > Text'Last or else Begins (Text (Best_Byte));
         end loop;
      end if;
      return Best_Byte;
   end Place_At;

   --  Visit each line on the page, first byte to last, the spaces between
   --  two of them left out.
   procedure Each_Line (Page : Page_Text; Visit : not null access procedure (First : Positive; Last : Natural)) is
      Text   : constant String := Ada.Strings.Unbounded.To_String (Page.Text);
      Index  : Natural := 0;
      Before : Page_Box;
      Start  : Positive := 1;

      --  The last byte of a line that ends before Byte, without its spaces.
      function Trimmed (Byte : Natural) return Natural is
         Last : Natural := Byte;
      begin
         while Last >= Start and then Text (Last) = ' ' loop
            Last := Last - 1;
         end loop;
         return Last;
      end Trimmed;
   begin
      for Byte in Text'Range loop
         if Begins (Text (Byte)) then
            Index := Index + 1;
            if Text (Byte) /= ' ' and then Index <= Natural (Page.Boxes.Length)
              and then Is_Placed (Page.Boxes (Index))
            then
               if Is_Placed (Before) and then not Same_Line (Before, Page.Boxes (Index)) then
                  Visit (Start, Trimmed (Byte - 1));
                  Start := Byte;
               end if;
               Before := Page.Boxes (Index);
            end if;
         end if;
      end loop;
      if Text'Length > 0 then
         Visit (Start, Trimmed (Text'Last));
      end if;
   end Each_Line;

   procedure Line_At (Page : Page_Text; Byte : Positive; First : out Positive; Last : out Natural) is
      From : Positive := 1;
      To   : Natural := 0;

      procedure Visit (First : Positive; Last : Natural) is
      begin
         if First <= Byte then
            From := First;
            To := Last;
         end if;
      end Visit;
   begin
      Each_Line (Page, Visit'Access);
      First := From;
      Last := To;
   end Line_At;

   function Copied (Page : Page_Text; First : Positive; Last : Natural; Line_Break : String) return String is
      Result : Ada.Strings.Unbounded.Unbounded_String;
      Any    : Boolean := False;

      procedure Visit (First : Positive; Last : Natural) is
         From : constant Positive := Positive'Max (First, Copied.First);
         To   : constant Natural := Natural'Min (Last, Copied.Last);
      begin
         if From <= To then
            if Any then
               Ada.Strings.Unbounded.Append (Result, Line_Break);
            end if;
            Any := True;
            Ada.Strings.Unbounded.Append (Result, Ada.Strings.Unbounded.Slice (Page.Text, From, To));
         end if;
      end Visit;
   begin
      Each_Line (Page, Visit'Access);
      return Ada.Strings.Unbounded.To_String (Result);
   end Copied;

end Files.Document_Text;
