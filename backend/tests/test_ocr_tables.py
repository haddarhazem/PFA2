import unittest
from app.services.ocr_service import extract_invoice_fields

class TestOcrTableParsing(unittest.TestCase):
    def test_standard_table_extraction(self):
        markdown = """
        # Facture 12345
        Vendor Name
        
        | Désignation | Qté | P.U | Montant |
        |---|---|---|---|
        | Ordinateur Portable | 2 | 1 500,000 | 3000.00 |
        | Souris Sans Fil | 5 | 45,50 | 227.50 |
        """
        result = extract_invoice_fields(markdown)
        items = result.get("line_items", [])
        
        self.assertEqual(len(items), 2)
        self.assertEqual(items[0]["description"], "Ordinateur Portable")
        self.assertEqual(items[0]["quantity"], 2.0)
        self.assertEqual(items[0]["unit_price"], 1500.0)
        self.assertEqual(items[0]["total_price"], 3000.0)

    def test_ignore_subtotal_rows(self):
        markdown = """
        | Description | Qty | Prix | Total |
        |---|---|---|---|
        | Clavier Mécanique | 1 | 100.0 | 100.0 |
        | Net à payer | | | 100.0 |
        | Total TVA | | | 19.0 |
        """
        result = extract_invoice_fields(markdown)
        items = result.get("line_items", [])
        
        # Should only capture the actual product, ignoring "Net à payer" and "Total TVA"
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["description"], "Clavier Mécanique")

    def test_currency_symbols_in_amounts(self):
        markdown = """
        | Produit | Quantité | P.U | TTC |
        |---|---|---|---|
        | Ecran 24" | 1.0 | 350,00 TND | 350.00TND |
        """
        result = extract_invoice_fields(markdown)
        items = result.get("line_items", [])
        
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["unit_price"], 350.0)

if __name__ == "__main__":
    unittest.main()