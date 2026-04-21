import logging
from firebase_admin import messaging

logger = logging.getLogger("pfa2")

def send_invoice_processed_notification(fcm_token: str, invoice_id: str) -> None:
    """Sends a silent data notification via Firebase Cloud Messaging."""
    if not fcm_token:
        return

    logger.info(f"Sending FCM notification for invoice {invoice_id}")
    
    message = messaging.Message(
        data={
            'type': 'invoice_update',
            'invoiceId': str(invoice_id),
            'status': 'completed',
        },
        token=fcm_token,
    )

    try:
        response = messaging.send(message)
        logger.info(f"Successfully sent FCM message: {response}")
    except Exception as e:
        logger.error(f"Failed to send FCM message: {e}")