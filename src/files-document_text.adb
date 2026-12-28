with Ada.Strings.Unbounded;

package body Files.Document_Text is

   use type Interfaces.Unsigned_16;

   function Boxes_Of (Page : Page_Text; First : Positive; Last : Natural) return Box_Vectors.Vector is
      Found : Box_Vectors.Vector;
      --  The character the byte looked at belongs to.
      Index : Natural := 0;

      --  Whether a character is on the line the last box is on: its middle
      --  is between that box's top and bottom, and it goes on from it.
      function Goes_On (Box : Page_Box) return Boolean is
         Middle : constant Interfaces.Unsigned_16 := Box.Top + (Box.Bottom - Box.Top) / 2;
      begin
         return Middle >= Found.Last_Element.Top and then Middle <= Found.Last_Element.Bottom;
      end Goes_On;
   begin
      for Byte in 1 .. Natural'Min (Last, Ada.Strings.Unbounded.Length (Page.Text)) loop
         --  A byte that goes on with a character begins with the bits 10.
         if Character'Pos (Ada.Strings.Unbounded.Element (Page.Text, Byte)) not in 16#80# .. 16#BF# then
            Index := Index + 1;
            if Byte >= First and then Index <= Natural (Page.Boxes.Length) then
               declare
                  Box : constant Page_Box := Page.Boxes (Index);
               begin
                  if Box.Right <= Box.Left or else Box.Bottom <= Box.Top then
                     null;
                  elsif Found.Is_Empty or else not Goes_On (Box) then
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

end Files.Document_Text;
