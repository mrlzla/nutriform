module
public import NutriForm.Validation.OmegaEvents
public import NutriForm.Validation.OmegaTrials

@[expose] public section
namespace CLI.Omega
open NutriForm.Validation

def help := "nutriform omega joint | events | trials                  (dietary fats, EPA and heart outcomes)"

def run : List String → IO UInt32
  | ["joint"] => OmegaJoint.run
  | ["events"] => OmegaEvents.run
  | ["trials"] => OmegaTrials.run
  | ["--help"] => do
    IO.println help
    return 0
  | _ => do
    IO.eprintln help
    return 2

end CLI.Omega
